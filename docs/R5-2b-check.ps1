# R5-2b 验收（接口层）：R5-2 实测反馈的 4 个修复
#   A 草稿可编辑：PUT /exam/paper/{id} 改名/改时长/改阅卷方式/换题重算总分；已发布卷不可编辑
#   B 撤回后再发布同一班级：复活已逻辑删除的绑定行（不再 0 班 0 人 / 不再静默成功）
#   C 成绩未发布脱敏：交卷响应 / 我的成绩 / 复盘 / 统计 不暴露分数、对错、正确答案；教师端不受限
#   D 模拟「发布成绩」(exam_paper_class.score_released=1) 后学生端恢复可见
# 用法：pwsh -NoProfile -ExecutionPolicy Bypass -File docs\R5-2b-check.ps1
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

function HasProp($obj, [string]$name) {
    return ($null -ne $obj -and $null -ne $obj.PSObject -and $null -ne $obj.PSObject.Properties[$name] -and $null -ne $obj.PSObject.Properties[$name].Value)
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
            # 兜底：清掉没有主记录的孤儿答案行（上次失败用例的事务/清理残渣会占 uk_record_sub，导致新记录撞键）
            Sql "DELETE a FROM kxm_exam.exam_answer a LEFT JOIN kxm_exam.exam_examination_record r ON r.id=a.exam_record_id WHERE r.id IS NULL" | Out-Null
        }
        $mids = @(Sql "SELECT id FROM kxm_system.sys_message WHERE title LIKE '新测验发布：R5-2b%'" | ForEach-Object { "$_".Trim() } | Where-Object { $_ -match '^\d+$' })
        if ($mids.Count -gt 0) {
            $in = ($mids -join ',')
            Sql "DELETE FROM kxm_system.sys_message_receiver WHERE message_id IN ($in)" | Out-Null
            Sql "DELETE FROM kxm_system.sys_message_read WHERE message_id IN ($in)" | Out-Null
            Sql "DELETE FROM kxm_system.sys_message WHERE id IN ($in)" | Out-Null
        }
    } catch { }
}

try {
    Cleanup
    $lisi = LoginToken 'T30101' 'kxm123456'
    $s403 = LoginToken '23301101' 'kxm123456'
    $admin = LoginToken 'admin' 'admin123'
    T 'A0 教师李四 / 学生403 / 管理员 登录成功' ($lisi -and $s403 -and $admin)

    $choiceAns = SqlOne "SELECT answer FROM kxm_exam.exam_subject_choices WHERE id=2"
    $shortAns = SqlOne "SELECT answer FROM kxm_exam.exam_subject_short_answer WHERE id=1"
    $choiceScore = [int](SqlOne "SELECT score FROM kxm_exam.exam_subject_choices WHERE id=2")
    $shortScore = [int](SqlOne "SELECT score FROM kxm_exam.exam_subject_short_answer WHERE id=1")

    # ================= A. 草稿可编辑 =================
    $r = Http 'POST' '/exam/paper' $lisi (J @{ examinationName = 'R5-2b-草稿原标题'; courseId = 2898; durationMinute = 60; gradeMode = 0; maxExamCnt = 1; subjects = @(@{ type = 0; id = 2 }) })
    $pD = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    Track $pD
    T 'A1 建草稿（只有 1 道单选，满分=单选分值）' ($pD -gt 0 -and (SqlOne "SELECT CONCAT(status,'|',total_score) FROM kxm_exam.exam_examination WHERE id=$pD") -eq "0|$choiceScore") "pD=$pD row=$(SqlOne "SELECT CONCAT(status,'|',total_score) FROM kxm_exam.exam_examination WHERE id=$pD")"

    $upd = @{ examinationName = 'R5-2b-草稿已修改'; courseId = 2898; durationMinute = 45; gradeMode = 1; maxExamCnt = 2; subjects = @(@{ type = 0; id = 2 }, @{ type = 1; id = 1 }) }
    $r = Http 'PUT' "/exam/paper/$pD" $lisi (J $upd)
    T 'A2 编辑草稿 PUT /exam/paper/{id} 成功' ($r.Code -eq 200) "code=$($r.Code) msg=$($r.Msg)"

    $d = Http 'GET' "/exam/paper/$pD" $lisi
    $dd = if ($d.Json) { $d.Json.data } else { $null }
    T 'A3 卷面回显已更新：名称/时长/阅卷方式/次数上限/题量/总分' ($dd -and $dd.examinationName -eq 'R5-2b-草稿已修改' -and $dd.durationMinute -eq 45 -and $dd.gradeMode -eq 1 -and $dd.maxExamCnt -eq 2 -and $dd.questionCount -eq 2 -and $dd.totalScore -eq ($choiceScore + $shortScore)) "name=$($dd.examinationName) dur=$($dd.durationMinute) gm=$($dd.gradeMode) cnt=$($dd.questionCount) total=$($dd.totalScore)"
    $linkCnt = SqlOne "SELECT COUNT(*) FROM kxm_exam.exam_examination_subject WHERE examination_id=$pD AND is_deleted=0"
    T 'A4 题目关联已重建：有效关联 2 条（旧的单选关联已逻辑删除）' ($linkCnt -eq '2') "activeLinks=$linkCnt"

    # 发布后不可编辑
    $now = Get-Date
    $pub = Http 'POST' "/exam/paper/$pD/publish" $lisi (J @{ classIds = @(44); startTime = (Iso $now.AddMinutes(-1)); endTime = (Iso $now.AddMinutes(30)) })
    T 'A5 草稿发布到 class 44 成功（classCount=1 receiverCount=1）' ($pub.Code -eq 200 -and [int]$pub.Json.data.classCount -eq 1 -and [int]$pub.Json.data.receiverCount -eq 1) "code=$($pub.Code) classCount=$($pub.Json.data.classCount) receiver=$($pub.Json.data.receiverCount)"
    $r = Http 'PUT' "/exam/paper/$pD" $lisi (J $upd)
    T 'A6 已发布卷不可编辑（拒绝且提示先撤回）' ($r.Code -ne 200 -and $r.Msg -match '已发布') "code=$($r.Code) msg=$($r.Msg)"

    # ================= B. 撤回后再发布同一班级 =================
    $rc = Http 'POST' "/exam/paper/$pD/recall" $lisi (J @{ classId = 44 })
    T 'B1 撤回 class 44：无剩余班级 → 回到草稿 status=0' ($rc.Code -eq 200 -and [int]$rc.Json.data.remaining -eq 0 -and [int]$rc.Json.data.status -eq 0) "code=$($rc.Code) remaining=$($rc.Json.data.remaining) status=$($rc.Json.data.status)"
    $pub2 = Http 'POST' "/exam/paper/$pD/publish" $lisi (J @{ classIds = @(44); startTime = (Iso $now.AddMinutes(-1)); endTime = (Iso $now.AddMinutes(30)) })
    $cc = if ($pub2.Json -and $pub2.Json.data) { [int]$pub2.Json.data.classCount } else { -1 }
    $rr = if ($pub2.Json -and $pub2.Json.data) { [int]$pub2.Json.data.receiverCount } else { -1 }
    T 'B2 撤回后重新发布同一班级：classCount=1、receiverCount=1（修复前是 0/0）' ($pub2.Code -eq 200 -and $cc -eq 1 -and $rr -eq 1) "code=$($pub2.Code) classCount=$cc receiver=$rr msg=$($pub2.Msg)"
    T 'B3 数据库里有 1 条有效绑定（is_deleted=0）且 status=1' ((SqlOne "SELECT COUNT(*) FROM kxm_exam.exam_paper_class WHERE examination_id=$pD AND is_deleted=0") -eq '1' -and (SqlOne "SELECT status FROM kxm_exam.exam_examination WHERE id=$pD") -eq '1') "activeBindings=$(SqlOne "SELECT COUNT(*) FROM kxm_exam.exam_paper_class WHERE examination_id=$pD AND is_deleted=0")"
    $sp = Http 'GET' '/exam/paper/page?pageNum=1&pageSize=100' $s403
    $seen = @($sp.Json.data.list | Where-Object { [long]$_.id -eq $pD }).Count
    T 'B4 学生 403 的试卷列表能看到该卷（学生端已可见）' ($sp.Code -eq 200 -and $seen -eq 1) "code=$($sp.Code) seen=$seen"

    # ================= C. 成绩未发布脱敏 =================
    $st = Http 'POST' "/exam/answer/start/$pD" $s403
    $rec = if ($st.Json -and $st.Json.data) { [long]$st.Json.data.recordId } else { 0 }
    $qa = @($st.Json.data.questions) | Where-Object { [int]$_.type -eq 0 } | Select-Object -First 1
    $qb = @($st.Json.data.questions) | Where-Object { [int]$_.type -eq 1 } | Select-Object -First 1
    T 'C0 学生 403 开考成功（单选 + 简答）' ($st.Code -eq 200 -and $rec -gt 0 -and $null -ne $qa -and $null -ne $qb) "recordId=$rec"
    $null = Http 'POST' '/exam/answer/save' $s403 (J @{ recordId = $rec; subjectId = $qa.id; type = 0; answer = $choiceAns })
    $null = Http 'POST' '/exam/answer/save' $s403 (J @{ recordId = $rec; subjectId = $qb.id; type = 1; answer = $shortAns })
    $sub = Http 'POST' "/exam/answer/submit/$rec" $s403
    $subScoreNull = ($null -eq $sub.Json.data.score)
    $subDetails = @($sub.Json.data.details).Count
    T 'C1 交卷响应不返回分数与逐题明细（score=null、details=0、pendingManual=1）' ($sub.Code -eq 200 -and $subScoreNull -and $subDetails -eq 0 -and [int]$sub.Json.data.pendingManual -eq 1) "code=$($sub.Code) score=$(if($subScoreNull){'null'}else{$sub.Json.data.score}) details=$subDetails pending=$($sub.Json.data.pendingManual)"

    $my = Http 'GET' '/exam/answer/my-records' $s403
    $row = @($my.Json.data) | Where-Object { [long]$_.recordId -eq $rec } | Select-Object -First 1
    T 'C2 我的成绩：未发布 → scoreReleased=false、score=null、correctNumber=null' ($row -and $row.scoreReleased -eq $false -and $null -eq $row.score -and $null -eq $row.correctNumber) "scoreReleased=$($row.scoreReleased) score=$(if($null -eq $row.score){'null'}else{$row.score})"

    $dt = Http 'GET' "/exam/answer/record/$rec" $s403
    $dd2 = $dt.Json.data
    $ans0 = @($dd2.answers) | Select-Object -First 1
    $masked = $true
    foreach ($a in @($dd2.answers)) {
        if ($null -ne $a.rightAnswer -or $null -ne $a.score -or $null -ne $a.correct) { $masked = $false }
    }
    T 'C3 学生复盘：未发布 → scoreReleased=false、score=null、每题 rightAnswer/score/correct 均为 null' ($dt.Code -eq 200 -and $dd2.scoreReleased -eq $false -and $null -eq $dd2.score -and $masked) "scoreReleased=$($dd2.scoreReleased) score=$(if($null -eq $dd2.score){'null'}else{$dd2.score}) masked=$masked"

    $stats = Http 'GET' '/exam/answer/stats' $s403
    T 'C4 学生统计：未发布不参与最高分/平均分（bestScore=0、avgScore=0）' ($stats.Code -eq 200 -and [double]$stats.Json.data.bestScore -eq 0 -and [double]$stats.Json.data.avgScore -eq 0) "submitted=$($stats.Json.data.submitted) best=$($stats.Json.data.bestScore) avg=$($stats.Json.data.avgScore)"

    $td = Http 'GET' "/exam/answer/record/$rec" $lisi
    $td0 = @($td.Json.data.answers) | Select-Object -First 1
    T 'C5 教师看同一答卷不受限：score 有值、每题 rightAnswer 有值' ($td.Code -eq 200 -and $null -ne $td0.rightAnswer -and $null -ne $td.Json.data.correctNumber) "score=$($td.Json.data.score) correctNumber=$($td.Json.data.correctNumber)"

    # ================= D. 模拟发布成绩后学生端恢复可见 =================
    Sql "UPDATE kxm_exam.exam_paper_class SET score_released=1, score_release_time=NOW() WHERE examination_id=$pD AND class_id=44 AND is_deleted=0" | Out-Null
    $my2 = Http 'GET' '/exam/answer/my-records' $s403
    $row2 = @($my2.Json.data) | Where-Object { [long]$_.recordId -eq $rec } | Select-Object -First 1
    T 'D1 发布成绩后我的成绩：scoreReleased=true、score 恢复（客观题得分）' ($row2 -and $row2.scoreReleased -eq $true -and [int]$row2.score -eq $choiceScore) "scoreReleased=$($row2.scoreReleased) score=$($row2.score) correctNumber=$($row2.correctNumber)"
    $dt2 = Http 'GET' "/exam/answer/record/$rec" $s403
    $ra = @($dt2.Json.data.answers) | Where-Object { [int]$_.type -eq 0 } | Select-Object -First 1
    T 'D2 发布成绩后复盘：scoreReleased=true、分数/正确答案恢复' ($dt2.Code -eq 200 -and $dt2.Json.data.scoreReleased -eq $true -and -not [string]::IsNullOrEmpty([string]$ra.rightAnswer)) "score=$($dt2.Json.data.score) rightAnswer=$($ra.rightAnswer)"
} finally {
    Cleanup
}

Write-Host ("`n========== R5-2b 结果：PASS={0} FAIL={1} ==========" -f $pass, $fail)
if ($fail -gt 0) { exit 1 }