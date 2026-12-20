# F2-c 一致性红灯测试：先跑红，再改代码，再跑绿
# 用法：powershell -ExecutionPolicy Bypass -File .\docs\F2c-consistency.ps1
# 只测"数据一致性/幂等"这一类：同一题多条答案、分数超总分、并发交卷
$ErrorActionPreference = 'Continue'
$gw = 'http://127.0.0.1:8899'
$pass = 0; $fail = 0; $bugs = @()

function T($name, $cond, $detail) {
    if ($cond) { $script:pass++; Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green }
    else { $script:fail++; $script:bugs += $name; Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red }
}
function PostJson($url, $token, $obj) {
    $f = Join-Path $env:TEMP ("c-" + [guid]::NewGuid().ToString('N') + ".json")
    $o = Join-Path $env:TEMP ("c-" + [guid]::NewGuid().ToString('N') + ".out")
    $json = $obj | ConvertTo-Json -Depth 8
    [IO.File]::WriteAllText($f, $json, (New-Object Text.UTF8Encoding $false))
    $cargs = @('-s', '-o', $o, '-X', 'POST', $url, '-H', 'Content-Type: application/json; charset=utf-8', '--data-binary', "@$f")
    if ($token) { $cargs += @('-H', "Authorization: Bearer $token") }
    & curl.exe @cargs | Out-Null
    $res = [IO.File]::ReadAllText($o, [Text.Encoding]::UTF8)
    Remove-Item -LiteralPath $f, $o -Force -ErrorAction SilentlyContinue
    if (-not $res) { return $null }
    return ($res | ConvertFrom-Json)
}
function GetJson($url, $token) {
    $o = Join-Path $env:TEMP ("c-" + [guid]::NewGuid().ToString('N') + ".out")
    $cargs = @('-s', '-o', $o, $url)
    if ($token) { $cargs += @('-H', "Authorization: Bearer $token") }
    & curl.exe @cargs | Out-Null
    $res = [IO.File]::ReadAllText($o, [Text.Encoding]::UTF8)
    Remove-Item -LiteralPath $o -Force -ErrorAction SilentlyContinue
    if (-not $res) { return $null }
    return ($res | ConvertFrom-Json)
}
function Login($u, $p) { return (PostJson "$gw/api/auth/login" $null @{ username = $u; password = $p }).data.token }
function RunSql($sql) {
    $mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
    if (-not (Test-Path $mysql)) { return $false }
    $err = Join-Path $env:TEMP 'kxm-consistency-mysql.err'
    $p = Start-Process -FilePath $mysql -ArgumentList ('-uroot -p12345 -D kxm_exam -e "' + $sql + '"') -NoNewWindow -Wait -PassThru -RedirectStandardError $err
    return ($p.ExitCode -eq 0)
}

$teacher = Login 'teacher' 'teacher123'
$student = Login 'student' 'student123'

Write-Host "`n=== 准备：用示例考试（id=1，5 道单选、25 分、不限次） ===" -ForegroundColor Cyan
$start = PostJson "$gw/api/exam/answer/start/1" $student $null
$rid = $start.data.recordId
$qs = @($start.data.questions)
T "拿到 5 道题" ($qs.Count -eq 5) "recordId=$rid questions=$($qs.Count) totalScore=$($start.data.totalScore)"
$q1 = $qs[0]; $q2 = $qs[1]
$right1 = (GetJson "http://127.0.0.1:9005/inner/question/0/$($q1.id)" $null).data.answer

Write-Host "`n=== G1. 同一题用错误 type 再存一次（把单选当简答） ===" -ForegroundColor Cyan
$r = PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid; subjectId = $q1.id; type = 1; answer = "我把它当简答写" }
T "G1 题型与卷面不一致应被拒" ($r.code -ne 200) "code=$($r.code) msg=$($r.msg)"
# 无论接口是否拒绝，库里都不该留下第二行
$cnt = (& 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe' -uroot -p12345 -D kxm_exam -N -e "SELECT COUNT(*) FROM exam_answer WHERE exam_record_id=$rid AND subject_id=$($q1.id);" 2>$null | Out-String).Trim()
T "G1b 该题在库里只有 1 行答案" ($cnt -eq '1') "rows=$cnt"

Write-Host "`n=== G2. 同一题正常保存两次（同 type）应更新而非新增 ===" -ForegroundColor Cyan
PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid; subjectId = $q1.id; type = 0; answer = "A" } | Out-Null
PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid; subjectId = $q1.id; type = 0; answer = $right1 } | Out-Null
$cnt2 = (& 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe' -uroot -p12345 -D kxm_exam -N -e "SELECT COUNT(*) FROM exam_answer WHERE exam_record_id=$rid AND subject_id=$($q1.id);" 2>$null | Out-String).Trim()
T "G2 两次保存仍是 1 行" ($cnt2 -eq '1') "rows=$cnt2"

Write-Host "`n=== G3. 交卷后：分数不超总分、同一题只出现一次 ===" -ForegroundColor Cyan
$sub = PostJson "$gw/api/exam/answer/submit/$rid" $student $null
T "G3 交卷成功" ($sub.code -eq 200) "code=$($sub.code)"
$details = @($sub.data.details)
$dupQ1 = @($details | Where-Object { $_.subjectId -eq $q1.id }).Count
T "G3b 同一题在结果里只出现 1 次" ($dupQ1 -eq 1) "times=$dupQ1"
$sum = ($details | Measure-Object -Property score -Sum).Sum
T "G3c 逐题得分之和 ≤ 卷面总分" ($sum -le $start.data.totalScore) "sum=$sum total=$($start.data.totalScore)"
T "G3d 卷面分与逐题之和一致（无凭空加分）" ($sum -eq $sub.data.score) "sum=$sum recordScore=$($sub.data.score)"
$dataRows = (& 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe' -uroot -p12345 -D kxm_exam -N -e "SELECT COUNT(*) FROM exam_answer WHERE exam_record_id=$rid;" 2>$null | Out-String).Trim()
T "G3e 库里的答案行数 = 卷面题数（5）" ($dataRows -eq '5') "rows=$dataRows"

Write-Host "`n=== G4. 并发交卷：不能两边都当成功 ===" -ForegroundColor Cyan
$start2 = PostJson "$gw/api/exam/answer/start/1" $student $null
$rid2 = $start2.data.recordId
PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid2; subjectId = $start2.data.questions[0].id; type = 0; answer = $right1 } | Out-Null
$f1 = Join-Path $env:TEMP 'c-sub1.out'; $f2 = Join-Path $env:TEMP 'c-sub2.out'
# Start-Process 的 ArgumentList 数组不会自动加引号，header 里的空格会把参数拆散（会收到 401）
$args1 = '-s -o "' + $f1 + '" -X POST "' + "$gw/api/exam/answer/submit/$rid2" + '" -H "Authorization: Bearer ' + $student + '"'
$p1 = Start-Process -FilePath 'curl.exe' -ArgumentList $args1 -NoNewWindow -PassThru
$args2 = '-s -o "' + $f2 + '" -X POST "' + "$gw/api/exam/answer/submit/$rid2" + '" -H "Authorization: Bearer ' + $student + '"'
$p2 = Start-Process -FilePath 'curl.exe' -ArgumentList $args2 -NoNewWindow -PassThru
$p1.WaitForExit(30000) | Out-Null; $p2.WaitForExit(30000) | Out-Null
$c1 = (([IO.File]::ReadAllText($f1, [Text.Encoding]::UTF8)) | ConvertFrom-Json)
$c2 = (([IO.File]::ReadAllText($f2, [Text.Encoding]::UTF8)) | ConvertFrom-Json)
$okCount = @(@($c1, $c2) | Where-Object { $_.code -eq 200 }).Count
T "G4 并发交卷只有一次成功" ($okCount -eq 1) "codes=$($c1.code),$($c2.code)"
$row = (& 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe' -uroot -p12345 -D kxm_exam -N -e "SELECT score,submit_status FROM exam_examination_record WHERE id=$rid2;" 2>$null | Out-String).Trim()
T "G4b 记录分数只算一次（应为 5 分）" ($row -match '^5\s+1$') "score/status=$row"
Remove-Item -LiteralPath $f1, $f2 -Force -ErrorAction SilentlyContinue

Write-Host "`n=== 5. 清理 ===" -ForegroundColor Cyan
$ok = RunSql "DELETE FROM exam_answer WHERE exam_record_id IN ($rid,$rid2); DELETE FROM exam_examination_record WHERE id IN ($rid,$rid2);"
T "清理测试答卷" $ok "rid=$rid rid2=$rid2"

Write-Host ""
Write-Host ("RESULT: {0} passed, {1} failed" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { Write-Host ("FAILED: " + ($bugs -join ' | ')) -ForegroundColor Red; exit 1 }