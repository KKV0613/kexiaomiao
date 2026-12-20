# F2-b 验收：题库服务拆分后的接口与链路断言
# 用法：powershell -ExecutionPolicy Bypass -File .\docs\F2b-check.ps1
$ErrorActionPreference = 'Continue'
$gw = 'http://127.0.0.1:8899'
$qs = 'http://127.0.0.1:9005'
$ex = 'http://127.0.0.1:9004'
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

Write-Host "=== 1. 服务独立可用 ===" -ForegroundColor Cyan
try { $h = Invoke-RestMethod "$qs/actuator/health" -TimeoutSec 10; T "question health" ($h.status -eq 'UP') $h.status } catch { T "question health" $false $_.Exception.Message }
$probe = Invoke-RestMethod "$ex/exam/subject/stats" -TimeoutSec 10
T "exam 不再有题库接口(应非200)" ($probe.code -ne 200) "code=$($probe.code)"

$admin = Login 'admin' 'admin123'
$teacher = Login 'teacher' 'teacher123'
$student = Login 'student' 'student123'
T "login admin/teacher/student" ($admin -and $teacher -and $student) "ok"

Write-Host "`n=== 2. 网关路由到题库服务 ===" -ForegroundColor Cyan
$s = Invoke-RestMethod "$gw/api/exam/subject/stats" -Headers (Head $teacher) -TimeoutSec 20
T "题库统计(经网关)" ($s.code -eq 200) "single=$($s.data.single) total=$($s.data.total)"
$pg = Invoke-RestMethod "$gw/api/exam/subject/page?type=0&pageNum=1&pageSize=10" -Headers (Head $teacher) -TimeoutSec 20
T "题库分页(经网关)" ($pg.code -eq 200 -and $pg.data.list.Count -ge 1) "total=$($pg.data.total)"
$cat = Invoke-RestMethod "$gw/api/exam/subject/categories?type=-1" -Headers (Head $teacher) -TimeoutSec 20
T "题目分类" ($cat.code -eq 200) "count=$($cat.data.Count)"

Write-Host "`n=== 3. 权限隔离仍然生效（跨服务后不能丢） ===" -ForegroundColor Cyan
try {
    $r = Invoke-WebRequest "$gw/api/exam/subject/page?type=0" -Headers (Head $student) -UseBasicParsing -TimeoutSec 20
    $j=($r.Content|ConvertFrom-Json); T "student 访问题库被拦" ($j.code -eq 403) "code=$($j.code)"
} catch { $c = $_.Exception.Response.StatusCode.value__; T "student 访问题库被拦" ($c -eq 403) "http=$c" }
try {
    $r = Invoke-WebRequest "$gw/api/exam/subject/page?type=0" -UseBasicParsing -TimeoutSec 20
    T "无 token 访问题库 401" ($r.StatusCode -eq 401) "http=$($r.StatusCode)"
} catch { $c = $_.Exception.Response.StatusCode.value__; T "无 token 访问题库 401" ($c -eq 401) "http=$c" }

Write-Host "`n=== 4. 题库写操作（落到 kxm-question，不落 exam） ===" -ForegroundColor Cyan
$newQ = @{
    type         = 2
    subjectName  = "F2B auto judgement Q (ASCII name to avoid PS5.1 encoding issue)"
    answer       = "1"
    score        = 3
    analysis     = "自动测试产生的题目，测试完会删除"
    level        = 1
} | ConvertTo-Json
$created = Invoke-RestMethod "$gw/api/exam/subject" -Method Post -Headers (Head $teacher) -Body $newQ -ContentType 'application/json' -TimeoutSec 20
$qid = $created.data
T "新增判断题" ($created.code -eq 200 -and $qid -gt 0) "id=$qid"
$s2 = Invoke-RestMethod "$gw/api/exam/subject/stats" -Headers (Head $teacher) -TimeoutSec 20
T "统计数增加" ($s2.data.judgement -ge 1) "judgement=$($s2.data.judgement)"

Write-Host "`n=== 5. 随机组卷（exam 通过 Feign 向 question 取题） ===" -ForegroundColor Cyan
$paper = @{ examinationName = "F2B smoke paper"; randomCount = 3; status = 1; durationMinute = 30 } | ConvertTo-Json
$p = Invoke-RestMethod "$gw/api/exam/paper" -Method Post -Headers (Head $teacher) -Body $paper -ContentType 'application/json' -TimeoutSec 30
$pid2 = $p.data
T "随机组卷成功" ($p.code -eq 200 -and $pid2 -gt 0) "paperId=$pid2"
$d = Invoke-RestMethod "$gw/api/exam/paper/$pid2" -Headers (Head $teacher) -TimeoutSec 20
T "卷面装出(题目来自题库服务)" ($d.data.questions.Count -eq 3) "questions=$($d.data.questions.Count) totalScore=$($d.data.totalScore)"
$teachAns = @($d.data.questions | Where-Object { $_.answer }).Count
T "教师预览带答案(设计如此)" ($teachAns -eq 3) "withAnswer=$teachAns"
$ds = Invoke-RestMethod "$gw/api/exam/paper/$pid2" -Headers (Head $student) -TimeoutSec 20
$leak = @($ds.data.questions | Where-Object { $_.answer -or $_.analysis }).Count
T "学生卷面不含答案" ($leak -eq 0) "leak=$leak"

Write-Host "`n=== 6. 作答判分全链路（判分需要 Feign 取标准答案） ===" -ForegroundColor Cyan
$st = Invoke-RestMethod "$gw/api/exam/answer/start/$pid2" -Method Post -Headers (Head $student) -TimeoutSec 30
T "开始作答" ($st.code -eq 200 -and $st.data.recordId -gt 0) "recordId=$($st.data.recordId) questions=$($st.data.questions.Count)"
$rid = $st.data.recordId
# 全部按题库的正确答案作答（单选题答案来自题库服务）
foreach ($q in $st.data.questions) {
    $full = Invoke-RestMethod "$qs/inner/question/$($q.type)/$($q.id)" -TimeoutSec 10
    $ans = @{ recordId = $rid; subjectId = $q.id; type = $q.type; answer = $full.data.answer } | ConvertTo-Json
    Invoke-RestMethod "$gw/api/exam/answer/save" -Method Post -Headers (Head $student) -Body $ans -ContentType 'application/json' -TimeoutSec 20 | Out-Null
}
$sub = Invoke-RestMethod "$gw/api/exam/answer/submit/$rid" -Method Post -Headers (Head $student) -TimeoutSec 30
T "交卷判分" ($sub.code -eq 200) "score=$($sub.data.score)/$($sub.data.totalScore) correct=$($sub.data.correctNumber)"
T "判分正确(全对满分)" ($sub.data.score -eq $sub.data.totalScore) "score=$($sub.data.score)"
$dt = Invoke-RestMethod "$gw/api/exam/answer/record/$rid" -Headers (Head $teacher) -TimeoutSec 20
T "答卷复盘(教师)" ($dt.code -eq 200 -and $dt.data.answers.Count -eq 3) "answers=$($dt.data.answers.Count)"

Write-Host "`n=== 7. 清理测试数据 ===" -ForegroundColor Cyan
Invoke-RestMethod "$gw/api/exam/paper/$pid2" -Method Delete -Headers (Head $teacher) -TimeoutSec 20 | Out-Null
Invoke-RestMethod "$gw/api/exam/subject/2/$qid" -Method Delete -Headers (Head $teacher) -TimeoutSec 20 | Out-Null
$s3 = Invoke-RestMethod "$gw/api/exam/subject/stats" -Headers (Head $teacher) -TimeoutSec 20
T "测试题已删除" ($s3.data.judgement -eq $s2.data.judgement - 1) "judgement=$($s3.data.judgement)"
# 第 6 节以 student 身份完整交了一次卷，答卷与逐题答案必须一起清掉，否则会留在「我的成绩」里
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
if ((Test-Path $mysql) -and $rid) {
    $sql = "DELETE FROM exam_answer WHERE exam_record_id=$rid; DELETE FROM exam_examination_record WHERE id=$rid;"
    $errFile = Join-Path $env:TEMP 'kxm-mysql.err'
    $pr = Start-Process -FilePath $mysql -ArgumentList ('-uroot -p12345 -D kxm_exam -e "' + $sql + '"') -NoNewWindow -Wait -PassThru -RedirectStandardError $errFile
    Write-Host ("[CLEAN] 删除测试答卷 recordId={0} exit={1}" -f $rid, $pr.ExitCode) -ForegroundColor DarkGray
}

Write-Host ""
Write-Host ("RESULT: {0} passed, {1} failed" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { exit 1 }