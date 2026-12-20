# 角色权限分离自检：管理员 / 教师 / 学生
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File docs\auth-check.ps1
$ErrorActionPreference = 'Stop'
$base = 'http://127.0.0.1:8899/api'
$pass = 0; $fail = 0
$utf8NoBom = New-Object Text.UTF8Encoding $false

function Login([string]$u, [string]$p) {
    $body = "{`"username`":`"$u`",`"password`":`"$p`"}"
    $tmp = [IO.Path]::GetTempFileName()
    [IO.File]::WriteAllText($tmp, $body, $utf8NoBom)
    try {
        $raw = curl.exe -s -X POST "$base/auth/login" -H "Content-Type: application/json" --data-binary "@$tmp"
        return ($raw | ConvertFrom-Json).data.token
    } finally { Remove-Item $tmp -Force -ErrorAction SilentlyContinue }
}

function Call([string]$method, [string]$path, [string]$token, [string]$json) {
    $a = @('-s', '-X', $method, "$base$path")
    if ($token) { $a += @('-H', "Authorization: Bearer $token") }
    $tmp = $null
    if ($PSBoundParameters.ContainsKey('json') -and $json) {
        $tmp = [IO.Path]::GetTempFileName()
        [IO.File]::WriteAllText($tmp, $json, $utf8NoBom)
        $a += @('-H', 'Content-Type: application/json', '--data-binary', "@$tmp")
    }
    try {
        $raw = & curl.exe @a
        try { return ($raw | ConvertFrom-Json).code } catch { return $raw }
    } finally {
        if ($tmp) { Remove-Item $tmp -Force -ErrorAction SilentlyContinue }
    }
}

function Check([string]$name, $actual, $expect) {
    if ("$actual" -eq "$expect") {
        Write-Host ("[PASS] {0}  (code={1})" -f $name, $actual) -ForegroundColor Green
        $script:pass++
    } else {
        Write-Host ("[FAIL] {0}  expect={1} actual={2}" -f $name, $expect, $actual) -ForegroundColor Red
        $script:fail++
    }
}

# 返回完整响应对象（需要拿新建出来的 id 做清理时必须用这个，Call 只返回 code）
function CallRaw([string]$method, [string]$path, [string]$token, [string]$json) {
    $a = @('-s', '-X', $method, "$base$path")
    if ($token) { $a += @('-H', "Authorization: Bearer $token") }
    $tmp = $null
    if ($PSBoundParameters.ContainsKey('json') -and $json) {
        $tmp = [IO.Path]::GetTempFileName()
        [IO.File]::WriteAllText($tmp, $json, $utf8NoBom)
        $a += @('-H', 'Content-Type: application/json', '--data-binary', "@$tmp")
    }
    try {
        $raw = & curl.exe @a
        try { return ($raw | ConvertFrom-Json) } catch { return $null }
    } finally {
        if ($tmp) { Remove-Item $tmp -Force -ErrorAction SilentlyContinue }
    }
}

Write-Host "=== 1. 三种角色登录 ===" -ForegroundColor Cyan
$admin = Login 'admin' 'admin123'
$teacher = Login 'teacher' 'teacher123'
$student = Login 'student' 'student123'
Check 'admin 登录' ($(if ($admin) { 'ok' } else { 'empty' })) 'ok'
Check 'teacher 登录' ($(if ($teacher) { 'ok' } else { 'empty' })) 'ok'
Check 'student 登录' ($(if ($student) { 'ok' } else { 'empty' })) 'ok'

Write-Host "=== 2. 角色编码下发 ===" -ForegroundColor Cyan
function MeRoles([string]$token) {
    $raw = curl.exe -s "$base/system/user/me" -H "Authorization: Bearer $token"
    $obj = $raw | ConvertFrom-Json
    return ($obj.data.roles -join ',')
}
Check 'teacher -> role_teacher' (MeRoles $teacher) 'role_teacher'
Check 'student -> role_student' (MeRoles $student) 'role_student'
Check 'admin -> role_admin' (MeRoles $admin) 'role_admin'

Write-Host "=== 3. 题库维护 ===" -ForegroundColor Cyan
$q = '{"type":2,"subjectName":"权限自检：地球是圆的（判断）","answer":"1","score":5}'
$qCreated = CallRaw 'POST' '/exam/subject' $teacher $q
$selfTestQid = if ($qCreated) { $qCreated.data } else { $null }
Check 'teacher 新增题目' ($(if ($qCreated) { $qCreated.code } else { 'null' })) 200
Check 'student 新增题目被拒' (Call 'POST' '/exam/subject' $student $q) 403
Check 'student 查题库被拒' (Call 'GET' '/exam/subject/stats' $student) 403
Check 'teacher 查题库允许' (Call 'GET' '/exam/subject/stats' $teacher) 200

Write-Host "=== 4. 组卷发布 ===" -ForegroundColor Cyan
$paper = '{"examinationName":"权限自检卷（可删）","durationMinute":30,"status":0,"type":0,"randomCount":1}'
Check 'student 新建试卷被拒' (Call 'POST' '/exam/paper' $student $paper) 403
$pCreated = CallRaw 'POST' '/exam/paper' $teacher $paper
$selfTestPid = if ($pCreated) { $pCreated.data } else { $null }
Check 'teacher 新建试卷允许' ($(if ($pCreated) { $pCreated.code } else { 'null' })) 200

Write-Host "=== 5. 参加考试 ===" -ForegroundColor Cyan
Check 'teacher 开始答题被拒' (Call 'POST' '/exam/answer/start/1' $teacher) 403
Check 'admin 开始答题被拒（管理员不参加答题）' (Call 'POST' '/exam/answer/start/1' $admin) 403
Check 'student 开始答题允许' (Call 'POST' '/exam/answer/start/1' $student) 200

Write-Host "=== 6. 成绩 ===" -ForegroundColor Cyan
Check 'student 查全量成绩被拒' (Call 'GET' '/exam/answer/records?pageNum=1&pageSize=5' $student) 403
Check 'teacher 查全量成绩允许' (Call 'GET' '/exam/answer/records?pageNum=1&pageSize=5' $teacher) 200
Check 'admin 查全量成绩允许' (Call 'GET' '/exam/answer/records?pageNum=1&pageSize=5' $admin) 200
Check 'student 查自己成绩允许' (Call 'GET' '/exam/answer/my-records' $student) 200

Write-Host "=== 7. 边界 ===" -ForegroundColor Cyan
Check '无 token 调题库' (Call 'GET' '/exam/subject/stats' '') 401
Check '空请求体返回 400' (Call 'POST' '/exam/subject' $teacher) 400
Check 'teacher 查学生资料允许' (Call 'GET' '/system/user/5' $teacher) 200
Check 'student 查他人资料被拒' (Call 'GET' '/system/user/4' $student) 403

Write-Host "=== 8. 清理本次自检产生的数据 ===" -ForegroundColor Cyan
# 自检脚本必须自身幂等：不清理会导致每次运行都给题库和试卷列表加垃圾数据
if ($selfTestPid) {
    $d1 = CallRaw 'DELETE' "/exam/paper/$selfTestPid" $teacher
    Write-Host ("[CLEAN] 删除自检试卷 id={0}  code={1}" -f $selfTestPid, $(if ($d1) { $d1.code } else { 'null' })) -ForegroundColor DarkGray
}
if ($selfTestQid) {
    $d2 = CallRaw 'DELETE' "/exam/subject/2/$selfTestQid" $teacher
    Write-Host ("[CLEAN] 删除自检题目 id={0}  code={1}" -f $selfTestQid, $(if ($d2) { $d2.code } else { 'null' })) -ForegroundColor DarkGray
}
# 第 5 节以 student 身份"开始答题"会留下一条未交卷记录，不清会污染学生「我的成绩」列表。
# 注意：这里不能用 & $mysql 直接调 —— mysql.exe 会往 stderr 打一行密码警告，
# 在 $ErrorActionPreference='Stop' 下会被当成终止错误，整段清理就跳过不执行。用 Start-Process 收口。
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
if (Test-Path $mysql) {
    $sql = "DELETE a FROM exam_answer a JOIN exam_examination_record r ON a.exam_record_id=r.id WHERE r.user_id=5 AND r.examination_id=1 AND r.submit_status=0; DELETE FROM exam_examination_record WHERE user_id=5 AND examination_id=1 AND submit_status=0;"
    $errFile = Join-Path $env:TEMP 'kxm-mysql.err'
    $pr = Start-Process -FilePath $mysql -ArgumentList ('-uroot -p12345 -D kxm_exam -e "' + $sql + '"') -NoNewWindow -Wait -PassThru -RedirectStandardError $errFile
    Write-Host ("[CLEAN] 删除自检产生的未交卷答题记录（student / 示例考试） exit={0}" -f $pr.ExitCode) -ForegroundColor DarkGray
}

Write-Host ""
Write-Host ("结果：PASS={0}  FAIL={1}" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { exit 1 }