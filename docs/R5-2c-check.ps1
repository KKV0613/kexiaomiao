# R5-2c 验收（接口层）：R5 实测反馈的 2 个修复
#   A 跨题型同号题可正常开考/作答/交卷：五张题库表 id 各自自增，单选 id=1 与简答 id=1 不再撞 uk_record_sub
#      （唯一键改为 uk_record_sub_type(exam_record_id, subject_id, type)，服务端按卷面强制写 type）
#   B 学生未开考不能直接预览卷面：GET /exam/paper/{id} 对学生一律 403，只能「开始答题」后经 startExam 拿卷
# 用法：pwsh -NoProfile -ExecutionPolicy Bypass -File docs\R5-2c-check.ps1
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
            Sql "DELETE a FROM kxm_exam.exam_answer a LEFT JOIN kxm_exam.exam_examination_record r ON r.id=a.exam_record_id WHERE r.id IS NULL" | Out-Null
        }
        $mids = @(Sql "SELECT id FROM kxm_system.sys_message WHERE title LIKE '新测验发布：R5-2c%'" | ForEach-Object { "$_".Trim() } | Where-Object { $_ -match '^\d+$' })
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
    T 'A0 教师李四 / 学生 23301101 登录成功' ($lisi -and $s403)

    $choiceAns = SqlOne "SELECT answer FROM kxm_exam.exam_subject_choices WHERE id=1"
    $choiceScore = [int](SqlOne "SELECT score FROM kxm_exam.exam_subject_choices WHERE id=1")
    $shortScore = [int](SqlOne "SELECT score FROM kxm_exam.exam_subject_short_answer WHERE id=1")

    # ================= A. 跨题型同号题（单选 id=1 + 简答 id=1）=================
    $r = Http 'POST' '/exam/paper' $lisi (J @{
        examinationName = 'R5-2c-同号跨题型'
        courseId = 2898; durationMinute = 60; gradeMode = 0; maxExamCnt = 1
        subjects = @(@{ type = 0; id = 1 }, @{ type = 1; id = 1 })
    })
    $paperNo = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    Track $paperNo
    T 'A1 建草稿：含单选 id=1 + 简答 id=1（跨题型同号），总分=两题之和' ($paperNo -gt 0 -and (SqlOne "SELECT total_score FROM kxm_exam.exam_examination WHERE id=$paperNo") -eq "$($choiceScore + $shortScore)") "p=$paperNo total=$(SqlOne "SELECT total_score FROM kxm_exam.exam_examination WHERE id=$paperNo")"

    $now = Get-Date
    $pub = Http 'POST' "/exam/paper/$paperNo/publish" $lisi (J @{ classIds = @(44); startTime = (Iso $now.AddMinutes(-1)); endTime = (Iso $now.AddMinutes(30)) })
    T 'A2 发布到 class 44 成功' ($pub.Code -eq 200 -and [int]$pub.Json.data.classCount -eq 1) "code=$($pub.Code) classCount=$($pub.Json.data.classCount)"

    $pv = Http 'GET' "/exam/paper/$paperNo" $s403
    T 'B1 学生未开考直接拉卷面 → 403（须走开始答题）' ($pv.Code -eq 403 -and $pv.Msg -match '开考后') "code=$($pv.Code) msg=$($pv.Msg)"

    $st = Http 'POST' "/exam/answer/start/$paperNo" $s403 ''
    $rec = if ($st.Json -and $st.Json.data) { [long]$st.Json.data.recordId } else { 0 }
    $qs = if ($st.Json -and $st.Json.data) { @($st.Json.data.questions) } else { @() }
    T 'A3 学生开考成功（修复前 500 Duplicate uk_record_sub）：2 题、带 recordId' ($st.Code -eq 200 -and $rec -gt 0 -and $qs.Count -eq 2) "code=$($st.Code) rec=$rec qs=$($qs.Count) msg=$($st.Msg)"
    T 'A4 开考后学生仍不能走 /exam/paper/{id} 预览（403）' ((Http 'GET' "/exam/paper/$paperNo" $s403).Code -eq 403)
    $rows = Sql "SELECT CONCAT(type,'-',subject_id) FROM kxm_exam.exam_answer WHERE exam_record_id=$rec ORDER BY type"
    T 'A5 开考预建答案行 2 条：type=0-1 与 type=1-1' (@($rows | Where-Object { "$_".Trim() -ne '' }).Count -eq 2 -and (@($rows) -contains '0-1') -and (@($rows) -contains '1-1')) "rows=$($rows -join ',')"

    $sv1 = Http 'POST' '/exam/answer/save' $s403 (J @{ recordId = $rec; subjectId = 1; type = 0; answer = $choiceAns })
    $sv2 = Http 'POST' '/exam/answer/save' $s403 (J @{ recordId = $rec; subjectId = 1; type = 1; answer = '检索、增强、生成' })
    T 'A6 分别保存单选(id=1,type=0)与简答(id=1,type=1)答案 → 都 200 且互不覆盖' ($sv1.Code -eq 200 -and $sv2.Code -eq 200 -and (SqlOne "SELECT answer FROM kxm_exam.exam_answer WHERE exam_record_id=$rec AND subject_id=1 AND type=0") -eq $choiceAns -and (SqlOne "SELECT answer FROM kxm_exam.exam_answer WHERE exam_record_id=$rec AND subject_id=1 AND type=1") -eq '检索、增强、生成') "sv=$($sv1.Code)/$($sv2.Code)"

    $bad = Http 'POST' '/exam/answer/save' $s403 (J @{ recordId = $rec; subjectId = 1; type = 3; answer = 'X' })
    T 'A7 传卷面没有的题型 type=3 → 被拒（题型与卷面不一致）' ($bad.Code -ne 200 -and $bad.Msg -match '题型与卷面不一致') "code=$($bad.Code) msg=$($bad.Msg)"

    $st2 = Http 'POST' "/exam/answer/start/$paperNo" $s403 ''
    $sa = if ($st2.Json -and $st2.Json.data) { $st2.Json.data.savedAnswers } else { $null }
    $k01 = if ($sa -and $sa.PSObject.Properties['0-1']) { [string]$sa.'0-1' } else { '' }
    $k11 = if ($sa -and $sa.PSObject.Properties['1-1']) { [string]$sa.'1-1' } else { '' }
    T 'A8 断线续答 savedAnswers 按 "type-id" 返回两道同号题的各自答案' ($st2.Code -eq 200 -and $k01 -eq $choiceAns -and $k11 -eq '检索、增强、生成') "0-1=$k01 1-1=$k11"

    $sub = Http 'POST' "/exam/answer/submit/$rec" $s403 ''
    $rowCnt = SqlOne "SELECT COUNT(*) FROM kxm_exam.exam_answer WHERE exam_record_id=$rec"
    $objScore = SqlOne "SELECT score FROM kxm_exam.exam_answer WHERE exam_record_id=$rec AND subject_id=1 AND type=0"
    $shortMark = SqlOne "SELECT CONCAT(mark_status,'|',grade_status) FROM kxm_exam.exam_answer WHERE exam_record_id=$rec AND subject_id=1 AND type=1"
    $recScore = SqlOne "SELECT score FROM kxm_exam.exam_examination_record WHERE id=$rec"
    T 'A9 交卷成功：答案行仍 2 条，单选判分正确，简答进人工批阅队列，成绩未发布不回传分数' ($sub.Code -eq 200 -and $rowCnt -eq '2' -and $objScore -eq "$choiceScore" -and $shortMark -eq '0|0' -and $recScore -eq "$choiceScore" -and ($null -eq $sub.Json.data.score)) "sub=$($sub.Code) rows=$rowCnt obj=$objScore short=$shortMark rec=$recScore subScore=$($sub.Json.data.score)"
} catch {
    T '脚本执行异常' $false "$($_.Exception.Message)"
} finally {
    Cleanup
}

Write-Host ("`nSUMMARY PASS={0} FAIL={1}" -f $pass, $fail)
if ($fail -gt 0) { exit 1 }
exit 0