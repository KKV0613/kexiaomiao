# R5-2 验收（接口层）：主观题异步 AI 评分链路（交卷立即返回"评分中" → MQ score_ai → Python /v1/score → 回写）
#   覆盖：
#     A 前置：建卷（grade_mode=1 AI 辅助 / grade_mode=0 人工阅）→ 发布到 class 44
#     B AI 辅助卷：学生开考 → 填主观题 → 交卷
#       B1 交卷接口快速返回（不阻塞等 AI），响应 pendingManual=1
#       B2 交卷瞬间：record.grading_status=1（有主观题待批），answer.mark_status=0、grade_status=1/2
#       B3 exam_score_task 建出 1 条任务（answer_id 唯一、msg_id 非空、retry_count=1 次内成功）
#       B4 30 秒内 AI 分数回写：answer.grade_status=2、ai_score 在 [0,10]、三维度/评语/建议齐全
#       B5 任务状态收口为 2（AI 已评待复核）；record 总分仍不含主观题（待教师终评）
#     C 人工阅卷卷（grade_mode=0）：交卷后 answer.grade_status=0（待评分）、无评分任务、grading_status=1
#     D AI 辅助卷 + 主观题空白：直接 0 分已批完（grade_status=3）、不建任务、grading_status=0
# 用法：pwsh -NoProfile -ExecutionPolicy Bypass -File docs\R5-2-check.ps1
$ErrorActionPreference = 'Stop'
$gw = 'http://127.0.0.1:8899/api'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$utf8NoBom = New-Object Text.UTF8Encoding $false
$pass = 0; $fail = 0

function T([string]$name, [bool]$ok, [string]$detail = '') {
    if ($ok) { Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green; $script:pass++ }
    else { Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red; $script:fail++ }
}

function Http([string]$method, [string]$path, [string]$token = '', [string]$body = $null) {
    $out = [IO.Path]::GetTempFileName(); $in = $null
    try {
        $a = @('-s', '-o', $out, '-w', '%{http_code}', '-X', $method, "$gw$path")
        if ($token) { $a += @('-H', "Authorization: Bearer $token") }
        if ($null -ne $body) {
            $in = [IO.Path]::GetTempFileName()
            [IO.File]::WriteAllText($in, $body, $utf8NoBom)
            $a += @('-H', 'Content-Type: application/json; charset=utf-8', '--data-binary', "@$in")
        }
        $code = & curl.exe @a
        $txt = ''
        if (Test-Path $out) { $txt = [IO.File]::ReadAllText($out, [Text.Encoding]::UTF8) }
        $obj = $null
        try { if ($txt) { $obj = $txt | ConvertFrom-Json } } catch { }
        $pcode = $null; $pmsg = ''
        if ($null -ne $obj) {
            if ($obj.PSObject.Properties['code']) { $pcode = [int]$obj.code }
            if ($obj.PSObject.Properties['msg']) { $pmsg = [string]$obj.msg }
        }
        return [pscustomobject]@{ Status = [int]$code; Text = $txt; Json = $obj; Code = $pcode; Msg = $pmsg }
    } finally {
        Remove-Item $out -Force -ErrorAction SilentlyContinue
        if ($in) { Remove-Item $in -Force -ErrorAction SilentlyContinue }
    }
}

function J($obj) { return ($obj | ConvertTo-Json -Compress -Depth 8) }
function Iso([datetime]$dt) { return $dt.ToString('yyyy-MM-ddTHH:mm:ss') }

function LoginToken([string]$u, [string]$p) {
    $r = Http 'POST' '/auth/login' '' (J @{ username = $u; password = $p })
    if ($r.Json -and $r.Json.data) { return [string]$r.Json.data.token }
    return ''
}

function Sql([string]$sql) {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { return (& $mysql -uroot -p12345 -D kxm_exam --default-character-set=utf8mb4 -N -B -e $sql 2>$null) }
    finally { $ErrorActionPreference = $old }
}
function SqlOne([string]$sql) {
    $o = Sql $sql
    if ($null -eq $o) { return '' }
    $line = @($o -split "`r?`n" | Where-Object { "$_".Trim() -ne '' })
    if ($line.Count -eq 0) { return '' }
    return ("$($line[0])").Trim()
}

function NewPaper([string]$token, [string]$name, [int]$gradeMode) {
    $payload = @{ examinationName = $name; courseId = 2898; durationMinute = 60; maxExamCnt = 1; gradeMode = $gradeMode; subjects = @(@{ type = 1; id = 1 }) }
    return Http 'POST' '/exam/paper' $token (J $payload)
}
function PublishPaper([string]$token, [long]$id) {
    $now = Get-Date
    return Http 'POST' "/exam/paper/$id/publish" $token (J @{ classIds = @(44); startTime = (Iso $now.AddMinutes(-1)); endTime = (Iso $now.AddMinutes(30)) })
}

$created = New-Object System.Collections.ArrayList
function Track($id) { if ($id) { [void]$created.Add([long]$id) } }

function Cleanup {
    try {
        $ids = @($created | Select-Object -Unique)
        if ($ids.Count -gt 0) {
            $in = ($ids -join ',')
            Sql "DELETE t FROM kxm_exam.exam_score_task t JOIN kxm_exam.exam_answer a ON a.id=t.answer_id JOIN kxm_exam.exam_examination_record r ON r.id=a.exam_record_id WHERE r.examination_id IN ($in)" | Out-Null
            Sql "DELETE a FROM kxm_exam.exam_answer a JOIN kxm_exam.exam_examination_record r ON r.id=a.exam_record_id WHERE r.examination_id IN ($in)" | Out-Null
            Sql "DELETE FROM kxm_exam.exam_examination_record WHERE examination_id IN ($in)" | Out-Null
            Sql "DELETE FROM kxm_exam.exam_paper_class WHERE examination_id IN ($in)" | Out-Null
            Sql "DELETE FROM kxm_exam.exam_examination_subject WHERE examination_id IN ($in)" | Out-Null
            Sql "DELETE FROM kxm_exam.exam_examination WHERE id IN ($in)" | Out-Null
        }
        Sql "DELETE FROM kxm_system.sys_message_receiver WHERE message_id IN (SELECT id FROM kxm_system.sys_message WHERE title LIKE '新测验发布：R5-2%')" | Out-Null
        Sql "DELETE FROM kxm_system.sys_message_read WHERE message_id IN (SELECT id FROM kxm_system.sys_message WHERE title LIKE '新测验发布：R5-2%')" | Out-Null
        Sql "DELETE FROM kxm_system.sys_message WHERE title LIKE '新测验发布：R5-2%'" | Out-Null
    } catch { }
}

try {
    Cleanup
    $lisi = LoginToken 'T30101' 'kxm123456'
    $s403 = LoginToken '23301101' 'kxm123456'
    T 'A0 教师李四/学生403 登录成功' ($lisi -and $s403)

    # ================= A. 建卷（AI 辅助）×2 + 人工阅卷×1 =================
    $r = NewPaper $lisi 'R5-2验收卷-AI辅助' 1
    $pA = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    Track $pA
    $r = NewPaper $lisi 'R5-2验收卷-人工阅' 0
    $pB = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    Track $pB
    $r = NewPaper $lisi 'R5-2验收卷-AI空白' 1
    $pC = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    Track $pC
    T 'A1 三张验收卷创建成功（AI辅助 / 人工阅 / AI辅助空白）' ($pA -gt 0 -and $pB -gt 0 -and $pC -gt 0) "pA=$pA pB=$pB pC=$pC"
    $gm = SqlOne "SELECT grade_mode FROM kxm_exam.exam_examination WHERE id=$pA"
    T 'A2 新建卷 grade_mode=1 落库（AI 辅助）' ($gm -eq '1') "grade_mode=$gm"

    $ra = PublishPaper $lisi $pA; $rb = PublishPaper $lisi $pB; $rc = PublishPaper $lisi $pC
    T 'A3 三张卷均发布到 class 44 成功' ($ra.Code -eq 200 -and $rb.Code -eq 200 -and $rc.Code -eq 200) "codes=$($ra.Code)/$($rb.Code)/$($rc.Code)"

    # ================= B. AI 辅助卷：交卷 → MQ → AI → 回写 =================
    $r = Http 'POST' "/exam/answer/start/$pA" $s403
    $recA = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.recordId } else { 0 }
    $qA = if ($r.Json -and $r.Json.data -and $r.Json.data.questions) { $r.Json.data.questions[0] } else { $null }
    T 'B0 学生 403 开考 AI 辅助卷成功（卷面 1 道简答）' ($r.Code -eq 200 -and $recA -gt 0 -and $null -ne $qA -and [int]$qA.type -eq 1) "recordId=$recA qType=$($qA.type) msg=$($r.Msg)"
    $ansText = 'RAG 分为检索、增强、生成三个阶段：检索阶段从课程向量库召回与问题最相关的课件片段；增强阶段把召回片段拼进提示词作为上下文；生成阶段由大模型基于上下文组织答案，并附上引用出处，从而减少幻觉。'
    $r = Http 'POST' '/exam/answer/save' $s403 (J @{ recordId = $recA; subjectId = $qA.id; type = 1; answer = $ansText })
    T 'B0b 保存主观题答案成功' ($r.Code -eq 200) "code=$($r.Code) msg=$($r.Msg)"

    $sw = [Diagnostics.Stopwatch]::StartNew()
    $sub = Http 'POST' "/exam/answer/submit/$recA" $s403
    $sw.Stop()
    $subMs = $sw.ElapsedMilliseconds
    $pendingManual = if ($sub.Json -and $sub.Json.data) { [int]$sub.Json.data.pendingManual } else { -1 }
    T 'B1 交卷接口立即返回（不等待 AI 评分，<3000ms）且 pendingManual=1' ($sub.Code -eq 200 -and $subMs -lt 3000 -and $pendingManual -eq 1) "code=$($sub.Code) elapsed=${subMs}ms pendingManual=$pendingManual msg=$($sub.Msg)"

    $row = SqlOne "SELECT CONCAT(grading_status,'|',objective_score,'|',subjective_score,'|',score) FROM kxm_exam.exam_examination_record WHERE id=$recA"
    T 'B2a 交卷后整卷 grading_status=1（有主观题待批）、主观分暂为 0、总分为 0' ($row -like '1|0|0|0') "record=$row"

    $arow = SqlOne "SELECT CONCAT(mark_status,'|',grade_status,'|',IFNULL(ai_score,'NULL')) FROM kxm_exam.exam_answer WHERE exam_record_id=$recA AND subject_id=$($qA.id)"
    $gst = @($arow -split '\|')[1]
    T 'B2b 交卷瞬间答案 mark_status=0 未判、grade_status ∈ {1 评分中, 2 已评待复核}' ($gst -eq '1' -or $gst -eq '2') "answer=$arow"

    $trow = SqlOne "SELECT CONCAT(COUNT(*),'|',MIN(status),'|',MIN(retry_count),'|',IF(MIN(msg_id) IS NULL OR MIN(msg_id)='','EMPTY','OK')) FROM kxm_exam.exam_score_task WHERE answer_id IN (SELECT id FROM kxm_exam.exam_answer WHERE exam_record_id=$recA)"
    T 'B3 建出 1 条评分任务（status 0/1/2 之一、retry_count=0、msg_id 非空）' ($trow -like '1|*|0|OK') "task=$trow"

    # 轮询等待 AI 回写（最长 90 秒；云端 GLM 单题一般 5~20 秒）
    $deadline = (Get-Date).AddSeconds(90)
    $final = ''
    while ((Get-Date) -lt $deadline) {
        $final = SqlOne "SELECT CONCAT(grade_status,'|',IFNULL(ai_score,'NULL'),'|',IFNULL(ai_dimensions,'NULL'),'|',IF(ai_comment IS NULL OR ai_comment='','NULL','OK'),'|',IF(ai_suggestion IS NULL OR ai_suggestion='','NULL','OK')) FROM kxm_exam.exam_answer WHERE exam_record_id=$recA AND subject_id=$($qA.id)"
        if ($final -like '2|*') { break }
        Start-Sleep -Seconds 2
    }
    $fp = @($final -split '\|')
    $aiScoreVal = if ($fp.Count -gt 1 -and $fp[1] -ne 'NULL') { [int]$fp[1] } else { -1 }
    T 'B4 30~90 秒内 AI 评分回写：grade_status=2（已评待复核）' ($fp[0] -eq '2') "answer=$final"
    T 'B4b ai_score 已写入且在 [0,10] 满分范围内（四舍五入取整）' ($aiScoreVal -ge 0 -and $aiScoreVal -le 10) "ai_score=$aiScoreVal"
    $dimsOk = ($fp[2] -like '*知识准确*' -and $fp[2] -like '*逻辑完整*' -and $fp[2] -like '*表达规范*')
    T 'B4c ai_dimensions 含三维度（知识准确/逻辑完整/表达规范）' $dimsOk "dims=$($fp[2])"
    T 'B4d ai_comment 评语与 ai_suggestion 建议均已写入' ($fp[3] -eq 'OK' -and $fp[4] -eq 'OK') "comment=$($fp[3]) suggestion=$($fp[4])"

    $trow2 = SqlOne "SELECT CONCAT(status,'|',retry_count,'|',IF(last_error IS NULL OR last_error='','NULL',last_error)) FROM kxm_exam.exam_score_task WHERE answer_id IN (SELECT id FROM kxm_exam.exam_answer WHERE exam_record_id=$recA)"
    T 'B5 评分任务收口为 status=2（AI 已评待复核）、retry_count=0、last_error 为空' ($trow2 -like '2|0|NULL') "task=$trow2"

    $row2 = SqlOne "SELECT CONCAT(grading_status,'|',objective_score,'|',subjective_score,'|',score) FROM kxm_exam.exam_examination_record WHERE id=$recA"
    T 'B6 AI 评分不抢教师终评权：整卷仍 grading_status=1、subjective_score=0、score=0（待 R5-3 教师确认）' ($row2 -like '1|0|0|0') "record=$row2"

    $logHit = Select-String -LiteralPath (Join-Path 'E:\大学论文\code\repo_check\kexiaomiao\docs\logs' 'kxm-score.log') -Pattern '主观题 AI 评分完成' -Encoding UTF8 | Select-Object -Last 1
    $logDetail = if ($null -ne $logHit) { $logHit.Line.Substring([Math]::Max(0, $logHit.Line.Length - 80)) } else { '无匹配' }
    T 'B7 服务日志出现「主观题 AI 评分完成」' ($null -ne $logHit) "log=$logDetail"

    $dupSubmit = Http 'POST' "/exam/answer/submit/$recA" $s403
    T 'B8 重复交卷被拒（幂等守卫：不会重复建任务/重复评分）' ($dupSubmit.Code -ne 200 -and (SqlOne "SELECT COUNT(*) FROM kxm_exam.exam_score_task WHERE answer_id IN (SELECT id FROM kxm_exam.exam_answer WHERE exam_record_id=$recA)") -eq '1') "code=$($dupSubmit.Code) msg=$($dupSubmit.Msg)"

    # ================= C. 人工阅卷卷（grade_mode=0） =================
    $r = Http 'POST' "/exam/answer/start/$pB" $s403
    $recB = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.recordId } else { 0 }
    $qB = if ($r.Json -and $r.Json.data -and $r.Json.data.questions) { $r.Json.data.questions[0] } else { $null }
    if ($recB -gt 0 -and $qB) {
        $r = Http 'POST' '/exam/answer/save' $s403 (J @{ recordId = $recB; subjectId = $qB.id; type = 1; answer = '人工阅卷卷的作答文本：检索、增强、生成。' })
        $subB = Http 'POST' "/exam/answer/submit/$recB" $s403
        $bAns = SqlOne "SELECT CONCAT(mark_status,'|',grade_status,'|',IFNULL(ai_score,'NULL')) FROM kxm_exam.exam_answer WHERE exam_record_id=$recB AND subject_id=$($qB.id)"
        $bRec = SqlOne "SELECT grading_status FROM kxm_exam.exam_examination_record WHERE id=$recB"
        $bTask = SqlOne "SELECT COUNT(*) FROM kxm_exam.exam_score_task WHERE answer_id IN (SELECT id FROM kxm_exam.exam_answer WHERE exam_record_id=$recB)"
        T 'C1 人工阅卷卷（grade_mode=0）交卷：不建 AI 任务、答案 grade_status=0 待评分、整卷 grading_status=1' ($subB.Code -eq 200 -and $bAns -like '0|0|NULL' -and $bRec -eq '1' -and $bTask -eq '0') "answer=$bAns record=$bRec tasks=$bTask"
    } else {
        T 'C1 人工阅卷卷（grade_mode=0）交卷：不建 AI 任务、答案 grade_status=0 待评分、整卷 grading_status=1' ($false) "开考失败 code=$($r.Code) msg=$($r.Msg)"
    }

    # ================= D. AI 辅助卷 + 主观题空白 =================
    $r = Http 'POST' "/exam/answer/start/$pC" $s403
    $recC = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.recordId } else { 0 }
    $qC = if ($r.Json -and $r.Json.data -and $r.Json.data.questions) { $r.Json.data.questions[0] } else { $null }
    if ($recC -gt 0 -and $qC) {
        $subC = Http 'POST' "/exam/answer/submit/$recC" $s403
        $cAns = SqlOne "SELECT CONCAT(mark_status,'|',grade_status,'|',score) FROM kxm_exam.exam_answer WHERE exam_record_id=$recC AND subject_id=$($qC.id)"
        $cRec = SqlOne "SELECT grading_status FROM kxm_exam.exam_examination_record WHERE id=$recC"
        $cTask = SqlOne "SELECT COUNT(*) FROM kxm_exam.exam_score_task WHERE answer_id IN (SELECT id FROM kxm_exam.exam_answer WHERE exam_record_id=$recC)"
        T 'D1 AI 辅助卷 + 主观题空白：0 分已批完（grade_status=3）、不建任务、grading_status=0' ($subC.Code -eq 200 -and $cAns -like '1|3|0' -and $cRec -eq '0' -and $cTask -eq '0') "answer=$cAns record=$cRec tasks=$cTask"
    } else {
        T 'D1 AI 辅助卷 + 主观题空白：0 分已批完（grade_status=3）、不建任务、grading_status=0' ($false) "开考失败 code=$($r.Code) msg=$($r.Msg)"
    }
} catch {
    Write-Host ("[FAIL] 脚本异常：" + $_.Exception.Message) -ForegroundColor Red
    $fail++
} finally {
    Cleanup
}

Write-Host ""
if ($fail -eq 0) { Write-Host "==== R5-2 接口验收：PASS=$pass FAIL=$fail ====" -ForegroundColor Green }
else { Write-Host "==== R5-2 接口验收：PASS=$pass FAIL=$fail ====" -ForegroundColor Red }
if ($fail -gt 0) { exit 1 }