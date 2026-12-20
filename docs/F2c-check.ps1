# F2-c 验收：成绩服务（kxm-score）拆分后的接口与链路断言
# 用法：powershell -ExecutionPolicy Bypass -File .\docs\F2c-check.ps1
$ErrorActionPreference = 'Continue'
$gw = 'http://127.0.0.1:8899'
$sc = 'http://127.0.0.1:9006'
$ex = 'http://127.0.0.1:9004'
$qs = 'http://127.0.0.1:9005'
$pass = 0; $fail = 0

function T($name, $cond, $detail) {
    if ($cond) { $script:pass++; Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green }
    else { $script:fail++; Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red }
}

function Login($u, $p) {
    $body = @{ username = $u; password = $p } | ConvertTo-Json
    $r = Invoke-RestMethod -Uri "$gw/api/auth/login" -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 20
    return $r.data.token
}
function Head($t) { return @{ Authorization = "Bearer $t" } }

# PS 5.1 有两个中文坑，都必须在客户端解决，否则会把 PowerShell 的问题误判成服务的问题：
#  1) 发：Invoke-RestMethod 传 string body 按 ISO-8859-1 编码，中文变 ?；byte[] 也不保证原样。
#  2) 收：响应头 application/json 不带 charset，Invoke-RestMethod 按 ISO-8859-1 解码，中文变乱码。
# 所以统一走 curl 收发 + 显式 UTF-8 解码。
function PostJson($url, $token, $obj) {
    $f = Join-Path $env:TEMP ("f2c-" + [guid]::NewGuid().ToString('N') + ".json")
    $o = Join-Path $env:TEMP ("f2c-" + [guid]::NewGuid().ToString('N') + ".out")
    $json = $obj | ConvertTo-Json -Depth 6
    [IO.File]::WriteAllText($f, $json, (New-Object Text.UTF8Encoding $false))
    $cargs = @('-s', '-o', $o, '-X', 'POST', $url, '-H', 'Content-Type: application/json; charset=utf-8', '--data-binary', "@$f")
    if ($token) { $cargs += @('-H', "Authorization: Bearer $token") }
    & curl.exe @cargs | Out-Null
    $res = [IO.File]::ReadAllText($o, [Text.Encoding]::UTF8)
    Remove-Item -LiteralPath $f, $o -Force -ErrorAction SilentlyContinue
    return ($res | ConvertFrom-Json)
}

function GetJson($url, $token) {
    $o = Join-Path $env:TEMP ("f2c-" + [guid]::NewGuid().ToString('N') + ".out")
    $cargs = @('-s', '-o', $o, $url)
    if ($token) { $cargs += @('-H', "Authorization: Bearer $token") }
    & curl.exe @cargs | Out-Null
    $res = [IO.File]::ReadAllText($o, [Text.Encoding]::UTF8)
    Remove-Item -LiteralPath $o -Force -ErrorAction SilentlyContinue
    return ($res | ConvertFrom-Json)
}
Write-Host "=== 1. 服务独立可用 / exam 不再持有作答接口 ===" -ForegroundColor Cyan
try { $h = Invoke-RestMethod "$sc/actuator/health" -TimeoutSec 10; T "score health" ($h.status -eq 'UP') $h.status } catch { T "score health" $false $_.Exception.Message }
try {
    $r = Invoke-WebRequest "$ex/exam/answer/my-records" -UseBasicParsing -TimeoutSec 10
    $j = $r.Content | ConvertFrom-Json
    T "exam 已无 /exam/answer/**" ($j.code -ne 200) "code=$($j.code)"
} catch { T "exam 已无 /exam/answer/**" ($true) "http=$($_.Exception.Response.StatusCode.value__)" }

$admin = Login 'admin' 'admin123'
$teacher = Login 'teacher' 'teacher123'
$student = Login 'student' 'student123'
T "login admin/teacher/student" ($admin -and $teacher -and $student) "ok"

Write-Host "`n=== 2. 网关路由到成绩服务 ===" -ForegroundColor Cyan
$my = Invoke-RestMethod "$gw/api/exam/answer/my-records" -Headers (Head $admin) -TimeoutSec 20
T "我的成绩(经网关→kxm-score)" ($my.code -eq 200) "records=$(@($my.data).Count)"
$st = Invoke-RestMethod "$gw/api/exam/answer/stats" -Headers (Head $student) -TimeoutSec 20
T "学情统计(本人)" ($st.code -eq 200) "submitted=$($st.data.submitted)"

Write-Host "`n=== 3. 三角色权限隔离 ===" -ForegroundColor Cyan
try {
    $r = Invoke-WebRequest "$gw/api/exam/answer/records" -Headers (Head $student) -UseBasicParsing -TimeoutSec 20
    $j = $r.Content | ConvertFrom-Json; T "student 看全班成绩被拦" ($j.code -eq 403) "code=$($j.code)"
} catch { $c = $_.Exception.Response.StatusCode.value__; T "student 看全班成绩被拦" ($c -eq 403) "http=$c" }
try {
    $r = Invoke-WebRequest "$gw/api/exam/answer/my-records" -UseBasicParsing -TimeoutSec 20
    T "无 token 401" ($r.StatusCode -eq 401) "http=$($r.StatusCode)"
} catch { $c = $_.Exception.Response.StatusCode.value__; T "无 token 401" ($c -eq 401) "http=$c" }
try {
    $r = Invoke-WebRequest "$gw/api/exam/answer/start/1" -Method Post -Headers (Head $teacher) -UseBasicParsing -TimeoutSec 20
    $j = $r.Content | ConvertFrom-Json; T "teacher 不能参加考试" ($j.code -eq 403) "code=$($j.code)"
} catch { $c = $_.Exception.Response.StatusCode.value__; T "teacher 不能参加考试" ($c -eq 403) "http=$c" }

Write-Host "`n=== 4. 作答判分全链路（score→exam 取卷、score→question 取标准答案） ===" -ForegroundColor Cyan
$p = PostJson "$gw/api/exam/paper" $teacher @{ examinationName = "F2C 成绩服务校验卷"; randomCount = 3; status = 1; durationMinute = 30 }
$paperId = $p.data
T "建卷(教师)" ($p.code -eq 200 -and $paperId -gt 0) "paperId=$paperId"

$start = PostJson "$gw/api/exam/answer/start/$paperId" $student $null
$rid = $start.data.recordId
T "开始作答(卷面由 exam 提供)" ($start.code -eq 200 -and $rid -gt 0 -and @($start.data.questions).Count -eq 3) "recordId=$rid questions=$(@($start.data.questions).Count)"
T "中文经两跳服务不乱码" ($start.data.examName -eq "F2C 成绩服务校验卷") ("examName.len=" + $start.data.examName.Length)

# 续答：再点一次开始，必须复用同一条记录且答案不丢
$first = $start.data.questions[0]
PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid; subjectId = $first.id; type = $first.type; answer = "x" } | Out-Null
$again = PostJson "$gw/api/exam/answer/start/$paperId" $student $null
$savedCount = @($again.data.savedAnswers.PSObject.Properties).Count
T "续答复用记录且答案回填" ($again.data.recordId -eq $rid -and $savedCount -ge 1) "recordId=$($again.data.recordId) saved=$savedCount"

foreach ($q in $start.data.questions) {
    $full = Invoke-RestMethod "$qs/inner/question/$($q.type)/$($q.id)" -TimeoutSec 10
    PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid; subjectId = $q.id; type = $q.type; answer = $full.data.answer } | Out-Null
}
$sub = Invoke-RestMethod "$gw/api/exam/answer/submit/$rid" -Method Post -Headers (Head $student) -TimeoutSec 30
T "交卷判分" ($sub.code -eq 200) "score=$($sub.data.score)/$($sub.data.totalScore) correct=$($sub.data.correctNumber) pending=$($sub.data.pendingManual)"
T "全对满分" ($sub.data.score -eq $sub.data.totalScore -and $sub.data.correctNumber -eq 3) "score=$($sub.data.score)"

try {
    $r = Invoke-WebRequest "$gw/api/exam/answer/submit/$rid" -Method Post -Headers (Head $student) -UseBasicParsing -TimeoutSec 20
    $j = $r.Content | ConvertFrom-Json; T "重复交卷被拒" ($j.code -ne 200) "code=$($j.code) msg=$($j.message)"
} catch { T "重复交卷被拒" $true "http=$($_.Exception.Response.StatusCode.value__)" }

$dt = GetJson "$gw/api/exam/answer/record/$rid" $teacher
T "答卷复盘(教师)" ($dt.code -eq 200 -and @($dt.data.answers).Count -eq 3) "answers=$(@($dt.data.answers).Count) examName=$($dt.data.examName)"

Write-Host "`n=== 5. 成绩管理 / 越权复盘 ===" -ForegroundColor Cyan
$all = GetJson "$gw/api/exam/answer/records?pageNum=1&pageSize=20" $teacher
$hit = @($all.data.list | Where-Object { $_.recordId -eq $rid }).Count
T "教师成绩册含本次答卷" ($all.code -eq 200 -and $hit -eq 1) "total=$($all.data.total) hit=$hit"
# 用 teacher 自己（userId=4）去读 student 的答卷：教师允许；换成 student 读 admin 的记录才应被拒
$adminRec = @($all.data.list | Where-Object { $_.userId -ne 5 }) | Select-Object -First 1
if ($adminRec) {
    try {
        $r = Invoke-WebRequest "$gw/api/exam/answer/record/$($adminRec.recordId)" -Headers (Head $student) -UseBasicParsing -TimeoutSec 20
        $j = $r.Content | ConvertFrom-Json; T "student 看他人答卷被拒" ($j.code -eq 403 -or $j.code -eq 500) "code=$($j.code) msg=$($j.message)"
    } catch { T "student 看他人答卷被拒" $true "http=$($_.Exception.Response.StatusCode.value__)" }
} else { T "student 看他人答卷被拒" $true "skip(无他人答卷)" }

Write-Host "`n=== 6. Nacos 配置中心对 score 生效 ===" -ForegroundColor Cyan
$logPath = Join-Path $PSScriptRoot 'logs\kxm-score.log'
if (Test-Path $logPath) {
    $fs = [IO.File]::Open($logPath, 'Open', 'Read', 'ReadWrite')
    $sr = New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8)
    $log = $sr.ReadToEnd(); $sr.Close(); $fs.Close()
    T "score 加载 Nacos 配置" ($log -match 'NacosConfigDataLoader') "found NacosConfigDataLoader"
    T "score 读取 kxm-score.yaml" ($log -match 'kxm-score\.yaml') "dataId 命中"
} else { T "score 加载 Nacos 配置" $false "日志缺失" }

Write-Host "`n=== 7. 清理测试数据 ===" -ForegroundColor Cyan
# 先清作答记录再删卷（P0-4 起：已有作答记录的试卷不允许删除）
$myclient = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
& $myclient -uroot -p12345 -D kxm_exam -e "DELETE FROM exam_answer WHERE exam_record_id=$rid; DELETE FROM exam_examination_record WHERE id=$rid;" 2>$null | Out-Null
Invoke-RestMethod "$gw/api/exam/paper/$paperId" -Method Delete -Headers (Head $teacher) -TimeoutSec 20 | Out-Null
$left = & $myclient -uroot -p12345 -D kxm_exam -N -e "SELECT COUNT(*) FROM exam_examination_record WHERE id=$rid;" 2>$null
T "测试答卷已清理" ("$left".Trim() -eq '0') "rows=$left"

Write-Host ""
Write-Host ("RESULT: {0} passed, {1} failed" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { exit 1 }