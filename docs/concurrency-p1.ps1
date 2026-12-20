# P1-2 并发边界验收（测试先行：先红灯→修→绿）
#   1) 同一学生并发 start 同一考试：必须幂等（全部成功且同一个 recordId、库里只 1 条记录、题行不重复）
#   2) 并发 save 同题：无 5xx、库里该题只 1 行、答案属于提交集合（含“答案行缺失时并发重建”边界）
#   3) 并发 publish：幂等、状态收敛到 1、不存在试卷报错
#   4) 重复/并发 delete：只有一次成功、其余「试卷不存在」、卷和题关联都删干净、无孤儿
#   5) 异常路径：未发布/不存在/超次数并发开考、已交卷/越卷/他人答卷/不存在答卷并发 save、无 token、publish×delete 并发一致性
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File .\docs\concurrency-p1.ps1
$ErrorActionPreference = 'Continue'
$gw = 'http://127.0.0.1:8899/api'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$pass = 0; $fail = 0

function T($name, $cond, $detail = '') {
    if ($cond) { $script:pass++; Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green }
    else { $script:fail++; Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red }
}

function Sql($q) {
    return (& $mysql -uroot -p12345 --default-character-set=utf8mb4 -D kxm_exam -N -B -e $q 2>$null | Out-String).Trim()
}

function Login($u, $p) {
    $body = @{ username = $u; password = $p } | ConvertTo-Json
    $r = Invoke-RestMethod -Uri "$gw/auth/login" -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 20
    return $r.data.token
}

function Req($method, $url, $obj, $token, [int]$timeout = 30) {
    $f = Join-Path $env:TEMP ("p12-" + [guid]::NewGuid().ToString('N') + ".req")
    $o = Join-Path $env:TEMP ("p12-" + [guid]::NewGuid().ToString('N') + ".out")
    $cargs = @('-s', '-o', $o, '-w', '%{http_code}', '-X', $method, $url, '--max-time', "$timeout")
    if ($null -ne $obj) {
        [IO.File]::WriteAllText($f, ($obj | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding $false))
        $cargs += @('-H', 'Content-Type: application/json; charset=utf-8', '--data-binary', "@$f")
    }
    if ($token) { $cargs += @('-H', "Authorization: Bearer $token") }
    $st = (& curl.exe @cargs) -join ''
    if (-not (Test-Path $o)) { $st = (& curl.exe @cargs) -join '' }
    $code = 0; [void][int]::TryParse("$st".Trim(), [ref]$code)
    $txt = ''
    if (Test-Path $o) { $txt = [IO.File]::ReadAllText($o, [Text.Encoding]::UTF8) }
    Remove-Item -LiteralPath $f, $o -Force -ErrorAction SilentlyContinue
    $json = $null; if ($txt) { try { $json = $txt | ConvertFrom-Json } catch { } }
    return [pscustomobject]@{ Status = $code; Text = $txt; Json = $json; Code = $(if ($json) { $json.code } else { $null }); Msg = $(if ($json) { $json.msg } else { $null }) }
}

# ---------- 真并发：.NET HttpClient SendAsync 同时发出，不等前一个返回 ----------
Add-Type -AssemblyName System.Net.Http
$handler = New-Object System.Net.Http.HttpClientHandler
$handler.UseProxy = $false
$handler.MaxConnectionsPerServer = 128
$client = New-Object System.Net.Http.HttpClient($handler)
$client.Timeout = [TimeSpan]::FromSeconds(60)

function Fire($method, $url, $obj, $token) {
    $m = New-Object System.Net.Http.HttpMethod($method)
    $req = New-Object System.Net.Http.HttpRequestMessage($m, $url)
    if ($token) { $req.Headers.TryAddWithoutValidation('Authorization', "Bearer $token") | Out-Null }
    if ($null -ne $obj) {
        $json = $obj | ConvertTo-Json -Depth 8
        $req.Content = New-Object System.Net.Http.StringContent($json, [Text.Encoding]::UTF8, 'application/json')
    }
    return $client.SendAsync($req)
}

# 发 N 个并发请求并等待全部完成，返回统一结构数组
function Burst($method, $url, $bodies, $token) {
    $tasks = @()
    foreach ($b in $bodies) { $tasks += (Fire $method $url $b $token) }
    try { [void][Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]$tasks) } catch { }
    $out = @()
    foreach ($t in $tasks) {
        $resp = $t.Result
        $txt = $resp.Content.ReadAsStringAsync().Result
        $json = $null; if ($txt) { try { $json = $txt | ConvertFrom-Json } catch { } }
        $out += [pscustomobject]@{ Status = [int]$resp.StatusCode; Text = $txt; Json = $json; Code = $(if ($json) { $json.code } else { $null }); Msg = $(if ($json) { $json.msg } else { $null }) }
    }
    return $out
}

function New-Paper($name, $status, $subjects, $extra) {
    $body = @{ examinationName = $name; status = $status; subjects = $subjects; durationMinute = 60; maxExamCnt = 0 }
    if ($extra) { foreach ($k in $extra.Keys) { $body[$k] = $extra[$k] } }
    $r = Req 'POST' "$gw/exam/paper" $body $teacher
    if ($r.Code -eq 200) { return [long]$r.Json.data }
    return 0
}

$teacher = Login 'teacher' 'teacher123'
$student = Login 'student' 'student123'
$admin   = Login 'admin' 'admin123'

$sub1 = @(@{ type = 0; id = 1 }, @{ type = 0; id = 2 })
$subOne = @(@{ type = 0; id = 1 })

# 清理上次残留（只动名字以「并发卷-」开头的测试卷及其记录/答案）
function Clean-Test {
    Sql "DELETE a FROM exam_answer a JOIN exam_examination_record r ON a.exam_record_id=r.id JOIN exam_examination e ON r.examination_id=e.id WHERE e.examination_name LIKE '并发卷-%'" | Out-Null
    Sql "DELETE r FROM exam_examination_record r JOIN exam_examination e ON r.examination_id=e.id WHERE e.examination_name LIKE '并发卷-%'" | Out-Null
    Sql "DELETE s FROM exam_examination_subject s JOIN exam_examination e ON s.examination_id=e.id WHERE e.examination_name LIKE '并发卷-%'" | Out-Null
    Sql "DELETE FROM exam_examination WHERE examination_name LIKE '并发卷-%'" | Out-Null
}
Clean-Test

try {
    Write-Host "`n=== S. 准备测试卷 ===" -ForegroundColor Cyan
    $pA = New-Paper '并发卷-开考' 1 $sub1
    $pB = New-Paper '并发卷-发布' 0 $subOne
    $pC = New-Paper '并发卷-删除' 0 $subOne
    $pD = New-Paper '并发卷-顺序删' 0 $subOne
    $pE = New-Paper '并发卷-未发布' 0 $subOne
    $pF = New-Paper '并发卷-限次' 1 $subOne @{ maxExamCnt = 1 }
    T 'S1 测试卷创建成功（A 开考卷 2 题 / B~F 辅助卷）' ($pA -gt 0 -and $pB -gt 0 -and $pC -gt 0 -and $pD -gt 0 -and $pE -gt 0 -and $pF -gt 0) "A=$pA B=$pB C=$pC D=$pD E=$pE F=$pF"
    if ($pA -le 0 -or $pB -le 0 -or $pC -le 0 -or $pD -le 0 -or $pE -le 0 -or $pF -le 0) { throw '测试卷准备失败' }

    Write-Host "`n=== A. 同一学生并发 start 同一考试（核心）===" -ForegroundColor Cyan
    $resA = Burst 'POST' "$gw/exam/answer/start/$pA" (@($null) * 10) $student
    $okA = @($resA | Where-Object { $_.Status -eq 200 -and $_.Code -eq 200 })
    T 'A1 10 个并发开考全部成功（无 500、无业务报错）' ($okA.Count -eq 10) "ok=$($okA.Count)/10 statuses=$(($resA | ForEach-Object { $_.Code }) -join ',')"
    $rids = @($okA | ForEach-Object { [long]$_.Json.data.recordId } | Select-Object -Unique)
    T 'A2 所有响应拿到同一个 recordId' ($rids.Count -eq 1) "distinctRecordIds=$($rids.Count) ids=$(($rids | Select-Object -First 5) -join ',')"
    $rid1 = if ($rids.Count -ge 1) { $rids[0] } else { 0 }
    $recCnt = Sql "SELECT COUNT(*) FROM exam_examination_record WHERE examination_id=$pA AND user_id=5"
    T 'A3 库里该生对该卷只有 1 条作答记录' ($recCnt -eq '1') "rows=$recCnt"
    $ansCnt = Sql "SELECT COUNT(*) FROM exam_answer WHERE exam_record_id=$rid1"
    T 'A4 该记录下答案行数 = 卷面题数 2（未重复建行）' ($ansCnt -eq '2') "rows=$ansCnt"
    $stt = Sql "SELECT submit_status FROM exam_examination_record WHERE id=$rid1"
    T 'A5 记录状态为未交卷(0)' ($stt -eq '0') "submit_status=$stt"
    $again = Req 'POST' "$gw/exam/answer/start/$pA" $null $student
    T 'A6 串行再次 start 仍返回同一 recordId（续答幂等）' ($again.Code -eq 200 -and [long]$again.Json.data.recordId -eq $rid1) "rid=$($again.Json.data.recordId)"
    $adminRes = Burst 'POST' "$gw/exam/answer/start/$pA" (@($null) * 3) $admin
    $adminAll403 = @($adminRes | Where-Object { $_.Code -eq 403 }).Count -eq 3
    $adminCnt = Sql "SELECT COUNT(*) FROM exam_examination_record WHERE examination_id=$pA AND user_id=1"
    T 'A7 管理员(admin)并发开考 3 次：全部 403 角色拒绝且不产生记录' ($adminAll403 -and $adminCnt -eq '0') "codes=$(($adminRes | ForEach-Object { $_.Code }) -join ',') rows=$adminCnt"

    Write-Host "`n=== B. 并发开考的异常路径 ===" -ForegroundColor Cyan
    $resB1 = Burst 'POST' "$gw/exam/answer/start/$pE" (@($null) * 5) $student
    $b1AllReject = @($resB1 | Where-Object { $_.Code -ne 200 -and "$($_.Msg)" -match '尚未发布' }).Count -eq 5
    $b1Rows = Sql "SELECT COUNT(*) FROM exam_examination_record WHERE examination_id=$pE"
    T 'B1 未发布试卷并发开考 5 次：全部拒绝「尚未发布」且 0 条记录' ($b1AllReject -and $b1Rows -eq '0') "rows=$b1Rows msgs=$(($resB1 | ForEach-Object { $_.Msg } | Select-Object -Unique) -join '|')"
    $resB2 = Burst 'POST' "$gw/exam/answer/start/999999999" (@($null) * 5) $student
    $b2AllReject = @($resB2 | Where-Object { $_.Code -ne 200 -and "$($_.Msg)" -match '试卷不存在' }).Count -eq 5
    T 'B2 不存在试卷并发开考 5 次：全部拒绝「试卷不存在」且无 5xx' ($b2AllReject -and @($resB2 | Where-Object { $_.Status -ge 500 }).Count -eq 0) "codes=$(($resB2 | ForEach-Object { $_.Code }) -join ',')"

    # 限次卷：先正常考完 1 次（maxExamCnt=1），再并发 start
    $fStart = Req 'POST' "$gw/exam/answer/start/$pF" $null $student
    $fRid = [long]$fStart.Json.data.recordId
    Req 'POST' "$gw/exam/answer/save" @{ recordId = $fRid; subjectId = 1; type = 0; answer = 'A' } $student | Out-Null
    $fSub = Req 'POST' "$gw/exam/answer/submit/$fRid" $null $student
    $resB3 = Burst 'POST' "$gw/exam/answer/start/$pF" (@($null) * 5) $student
    $b3Reject = @($resB3 | Where-Object { $_.Code -ne 200 -and "$($_.Msg)" -match '最多作答' }).Count -eq 5
    $fRows = Sql "SELECT COUNT(*) FROM exam_examination_record WHERE examination_id=$pF AND user_id=5"
    $fActive = Sql "SELECT COUNT(*) FROM exam_examination_record WHERE examination_id=$pF AND user_id=5 AND submit_status=0"
    T 'B3 限次卷已交 1 次后并发 start 5 次：全部拒绝「最多作答」且不多建记录' ($fSub.Code -eq 200 -and $b3Reject -and $fRows -eq '1' -and $fActive -eq '0') "sub=$($fSub.Code) rows=$fRows active=$fActive"
    $resB4 = Burst 'POST' "$gw/exam/answer/start/$pA" (@($null) * 5) $null
    T 'B4 无 token 并发 start 5 次：全部 401' (@($resB4 | Where-Object { $_.Status -eq 401 -and $_.Code -eq 401 }).Count -eq 5) "codes=$(($resB4 | ForEach-Object { $_.Code }) -join ',')"

    Write-Host "`n=== C. 并发 save 同题（正常路径）===" -ForegroundColor Cyan
    $bodies = @()
    for ($i = 0; $i -lt 10; $i++) { $bodies += @{ recordId = $rid1; subjectId = 1; type = 0; answer = "A$i" } }
    $resC = Burst 'POST' "$gw/exam/answer/save" $bodies $student
    $okC = @($resC | Where-Object { $_.Status -eq 200 -and $_.Code -eq 200 }).Count
    T 'C1 10 个并发 save 同一题全部成功（无 500/无死锁）' ($okC -eq 10) "ok=$okC/10 codes=$(($resC | ForEach-Object { $_.Code }) -join ',')"
    $rowC = Sql "SELECT COUNT(*) FROM exam_answer WHERE exam_record_id=$rid1 AND subject_id=1"
    T 'C2 库里该题只有 1 行答案' ($rowC -eq '1') "rows=$rowC"
    $finalAns = Sql "SELECT answer FROM exam_answer WHERE exam_record_id=$rid1 AND subject_id=1"
    $inSet = @('A0','A1','A2','A3','A4','A5','A6','A7','A8','A9') -contains $finalAns
    T 'C3 最终答案是 10 次提交值之一（不会出现撕裂/拼串）' $inSet "final=$finalAns"
    $rowsAll = Sql "SELECT COUNT(*) FROM exam_answer WHERE exam_record_id=$rid1"
    T 'C4 该记录答案行数仍为 2（没有多插行）' ($rowsAll -eq '2') "rows=$rowsAll"
    $subRes = Req 'POST' "$gw/exam/answer/submit/$rid1" $null $student
    $det = @($subRes.Json.data.details)
    $dup = @($det | Where-Object { $_.subjectId -eq 1 }).Count
    T 'C5 交卷成功且同一题只判 1 次（details 无重复题）' ($subRes.Code -eq 200 -and $dup -eq 1) "code=$($subRes.Code) times=$dup score=$($subRes.Json.data.score)"
    T 'C6 分数在合理范围（0 或 5，不超总分）' ($subRes.Code -eq 200 -and [int]$subRes.Json.data.score -ge 0 -and [int]$subRes.Json.data.score -le 10) "score=$($subRes.Json.data.score)/$($subRes.Json.data.totalScore)"

    Write-Host "`n=== D. 并发 save 的异常路径 ===" -ForegroundColor Cyan
    # D1 已交卷 record 并发 save
    $submittedAns = Sql "SELECT answer FROM exam_answer WHERE exam_record_id=$rid1 AND subject_id=1"
    $resD1 = Burst 'POST' "$gw/exam/answer/save" (@(@{ recordId = $rid1; subjectId = 1; type = 0; answer = 'HACK' }) * 5) $student
    $d1Reject = @($resD1 | Where-Object { $_.Code -ne 200 -and "$($_.Msg)" -match '已交卷' }).Count -eq 5
    $afterD1 = Sql "SELECT answer FROM exam_answer WHERE exam_record_id=$rid1 AND subject_id=1"
    T 'D1 已交卷后并发 save 5 次：全部拒绝「已交卷」，答案未被篡改' ($d1Reject -and $afterD1 -eq $submittedAns) "after=$afterD1"
    # 开第二份进行中的答卷 record2
    $s2 = Req 'POST' "$gw/exam/answer/start/$pA" $null $student
    $rid2 = [long]$s2.Json.data.recordId
    T 'D0 交卷后再开考生成新答卷 record2' ($s2.Code -eq 200 -and $rid2 -ne $rid1) "rid2=$rid2"
    $resD2 = Burst 'POST' "$gw/exam/answer/save" (@(@{ recordId = $rid2; subjectId = 3; type = 0; answer = 'X' }) * 5) $student
    $d2Reject = @($resD2 | Where-Object { $_.Code -ne 200 -and "$($_.Msg)" -match '不属于本试卷' }).Count -eq 5
    $d2Rows = Sql "SELECT COUNT(*) FROM exam_answer WHERE exam_record_id=$rid2 AND subject_id=3"
    T 'D2 并发 save 不属于本卷的题(3) 5 次：全部拒绝「不属于本试卷」，库里无脏行' ($d2Reject -and $d2Rows -eq '0') "rows=$d2Rows"
    $resD3 = Burst 'POST' "$gw/exam/answer/save" (@(@{ recordId = $rid2; subjectId = 1; type = 0; answer = 'X' }) * 5) $admin
    $d3Reject = @($resD3 | Where-Object { $_.Code -ne 200 }).Count -eq 5
    $d3Val = Sql "SELECT IFNULL(answer,'') FROM exam_answer WHERE exam_record_id=$rid2 AND subject_id=1"
    T 'D3 他人(admin)并发 save 5 次：全部被拒（越权），学生答案未被改' ($d3Reject -and $d3Val -eq '') "codes=$(($resD3 | ForEach-Object { $_.Code }) -join ',') val=$d3Val"
    $resD4 = Burst 'POST' "$gw/exam/answer/save" (@(@{ recordId = 999999999; subjectId = 1; type = 0; answer = 'X' }) * 5) $student
    $d4Reject = @($resD4 | Where-Object { $_.Code -ne 200 -and "$($_.Msg)" -match '答卷不存在' }).Count -eq 5
    T 'D4 并发 save 不存在答卷 5 次：全部拒绝「答卷不存在」' ($d4Reject -and @($resD4 | Where-Object { $_.Status -ge 500 }).Count -eq 0) "codes=$(($resD4 | ForEach-Object { $_.Code }) -join ',')"
    # D5 边界：该题答案行被删（历史脏数据/异常清理）后，10 个并发 save 同时走“插入”分支
    Sql "DELETE FROM exam_answer WHERE exam_record_id=$rid2 AND subject_id=2" | Out-Null
    $bodies5 = @()
    for ($i = 0; $i -lt 10; $i++) { $bodies5 += @{ recordId = $rid2; subjectId = 2; type = 0; answer = "B$i" } }
    $resD5 = Burst 'POST' "$gw/exam/answer/save" $bodies5 $student
    $okD5 = @($resD5 | Where-Object { $_.Status -eq 200 -and $_.Code -eq 200 }).Count
    $err5xx = @($resD5 | Where-Object { $_.Status -ge 500 -or $_.Code -eq 500 }).Count
    T 'D5 答案行缺失时 10 个并发 save：应全部成功、不得出现 500（并发插入冲突要兜住）' ($okD5 -eq 10 -and $err5xx -eq 0) "ok=$okD5/10 5xx=$err5xx statuses=$(($resD5 | ForEach-Object { $_.Status }) -join ',') msgs=$(($resD5 | ForEach-Object { $_.Msg } | Select-Object -Unique | Select-Object -First 2) -join '|')"
    $d5Rows = Sql "SELECT COUNT(*) FROM exam_answer WHERE exam_record_id=$rid2 AND subject_id=2"
    $d5Val = Sql "SELECT answer FROM exam_answer WHERE exam_record_id=$rid2 AND subject_id=2"
    T 'D6 并发重建后库里恰好 1 行且答案属于提交集合' ($d5Rows -eq '1' -and (@('B0','B1','B2','B3','B4','B5','B6','B7','B8','B9') -contains $d5Val)) "rows=$d5Rows val=$d5Val"

    Write-Host "`n=== E. 并发 publish ===" -ForegroundColor Cyan
    $resE = Burst 'POST' "$gw/exam/paper/$pB/publish" (@($null) * 10) $teacher
    $okE = @($resE | Where-Object { $_.Status -eq 200 -and $_.Code -eq 200 }).Count
    T 'E1 10 个并发 publish 全部成功（幂等）' ($okE -eq 10) "ok=$okE/10 codes=$(($resE | ForEach-Object { $_.Code }) -join ',')"
    $stE = Sql "SELECT status FROM exam_examination WHERE id=$pB"
    $detE = Req 'GET' "$gw/exam/paper/$pB" $null $teacher
    T 'E2 发布后状态=1 且卷面可读' ($stE -eq '1' -and $detE.Code -eq 200 -and [int]$detE.Json.data.status -eq 1) "db=$stE detail=$($detE.Json.data.status)"
    $resE3 = Burst 'POST' "$gw/exam/paper/999999999/publish" (@($null) * 5) $teacher
    T 'E3 并发 publish 不存在试卷 5 次：全部拒绝「试卷不存在」' (@($resE3 | Where-Object { $_.Code -ne 200 -and "$($_.Msg)" -match '试卷不存在' }).Count -eq 5) "codes=$(($resE3 | ForEach-Object { $_.Code }) -join ',')"
    $resE4 = Burst 'POST' "$gw/exam/paper/$pB/publish" (@($null) * 5) $student
    T 'E4 student 并发 publish 5 次：全部被网关按角色拒绝(code=403)' (@($resE4 | Where-Object { $_.Status -eq 200 -and $_.Code -eq 403 }).Count -eq 5) "codes=$(($resE4 | ForEach-Object { $_.Code }) -join ',')"

    Write-Host "`n=== F. 重复 / 并发 delete ===" -ForegroundColor Cyan
    $d1 = Req 'DELETE' "$gw/exam/paper/$pD" $null $teacher
    $d2 = Req 'DELETE' "$gw/exam/paper/$pD" $null $teacher
    T 'F1 顺序删除同一卷：第一次 200，第二次拒「试卷不存在」' ($d1.Code -eq 200 -and $d2.Code -ne 200 -and "$($d2.Msg)" -match '试卷不存在') "first=$($d1.Code) second=$($d2.Code)/$($d2.Msg)"
    $eD = Sql "SELECT COUNT(*) FROM exam_examination WHERE id=$pD AND is_deleted=0"
    $sD = Sql "SELECT COUNT(*) FROM exam_examination_subject WHERE examination_id=$pD AND is_deleted=0"
    T 'F2 删除后试卷行和题关联行都为 0（无孤儿）' ($eD -eq '0' -and $sD -eq '0') "exam=$eD subjects=$sD"
    $resF = Burst 'DELETE' "$gw/exam/paper/$pC" (@($null) * 10) $teacher
    $okF = @($resF | Where-Object { $_.Code -eq 200 }).Count
    $nfF = @($resF | Where-Object { $_.Code -ne 200 -and "$($_.Msg)" -match '试卷不存在' }).Count
    T 'F3 10 个并发 delete 同一卷：恰好 1 个成功、其余 9 个「试卷不存在」' ($okF -eq 1 -and $nfF -eq 9) "ok=$okF/10 notFound=$nfF codes=$(($resF | ForEach-Object { $_.Code }) -join ',')"
    $eC = Sql "SELECT COUNT(*) FROM exam_examination WHERE id=$pC AND is_deleted=0"
    $sC = Sql "SELECT COUNT(*) FROM exam_examination_subject WHERE examination_id=$pC AND is_deleted=0"
    T 'F4 并发删除后试卷行和题关联行都为 0（无孤儿）' ($eC -eq '0' -and $sC -eq '0') "exam=$eC subjects=$sC"
    $resF5 = Burst 'DELETE' "$gw/exam/paper/999999999" (@($null) * 5) $teacher
    T 'F5 并发删除不存在试卷 5 次：全部拒绝「试卷不存在」' (@($resF5 | Where-Object { $_.Code -ne 200 -and "$($_.Msg)" -match '试卷不存在' }).Count -eq 5) "codes=$(($resF5 | ForEach-Object { $_.Code }) -join ',')"
    # 有作答记录的卷不能删（回归边界）
    $recCntF = Sql "SELECT COUNT(*) FROM exam_examination_record WHERE examination_id=$pF"
    $delF = Req 'DELETE' "$gw/exam/paper/$pF" $null $teacher
    T 'F6 已有作答记录的试卷不允许删除（不得连带删掉学生成绩）' ($recCntF -gt '0' -and $delF.Code -ne 200 -and "$($delF.Msg)" -match '作答记录') "recs=$recCntF code=$($delF.Code) msg=$($delF.Msg)"

    Write-Host "`n=== G. publish 与 delete 并发时的最终一致性（3 轮）===" -ForegroundColor Cyan
    $gBad = 0; $gDetail = @()
    for ($i = 1; $i -le 3; $i++) {
        $pid2 = New-Paper "并发卷-发布删-$i" 0 $subOne
        $t1 = Fire 'POST' "$gw/exam/paper/$pid2/publish" $null $teacher
        $t2 = Fire 'DELETE' "$gw/exam/paper/$pid2" $null $teacher
        try { [void][Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]@($t1, $t2)) } catch { }
        $r1 = $t1.Result; $r2 = $t2.Result
        $j1 = ($r1.Content.ReadAsStringAsync().Result) | ConvertFrom-Json
        $j2 = ($r2.Content.ReadAsStringAsync().Result) | ConvertFrom-Json
        $rowsEx = Sql "SELECT COUNT(*) FROM exam_examination WHERE id=$pid2 AND is_deleted=0"
        $rowsSub = Sql "SELECT COUNT(*) FROM exam_examination_subject WHERE examination_id=$pid2 AND is_deleted=0"
        $stVal = Sql "SELECT IFNULL(MAX(status),-1) FROM exam_examination WHERE id=$pid2 AND is_deleted=0"
        $ok = ($j1.code -ne 500 -and $j2.code -ne 500) -and (
            ($rowsEx -eq '1' -and $stVal -eq '1' -and $rowsSub -eq '1') -or
            ($rowsEx -eq '0' -and $rowsSub -eq '0')
        )
        if (-not $ok) { $gBad++; $gDetail += "#$i publish=$($j1.code) delete=$($j2.code) ex=$rowsEx st=$stVal sub=$rowsSub" }
    }
    T 'G1 publish×delete 并发 3 轮：无 5xx、无孤儿关联；卷存在则必为已发布态' ($gBad -eq 0) ($gDetail -join ' ; ')
} finally {
    Clean-Test
}

Write-Host ""
Write-Host ("===== P1-2 并发: PASS={0} FAIL={1} =====" -f $pass, $fail) -ForegroundColor Yellow
if ($fail -gt 0) { exit 1 }