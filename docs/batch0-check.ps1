# 批次0 验收（接口层）：管理员退出答题 / 乱码测试卷清理 / 任务监控每课件仅最新一条
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File docs\batch0-check.ps1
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

function LoginToken([string]$u, [string]$p) {
    $r = Http 'POST' '/auth/login' '' (@{ username = $u; password = $p } | ConvertTo-Json -Compress)
    if ($r.Json -and $r.Json.data) { return [string]$r.Json.data.token }
    return ''
}

function Sql([string]$sql, [string]$db = 'kxm_course') {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { return (& $mysql -uroot -p12345 -D $db --default-character-set=utf8mb4 -N -B -e $sql 2>$null) }
    finally { $ErrorActionPreference = $old }
}

$admin = LoginToken 'admin' 'admin123'
$teacher = LoginToken 'teacher' 'teacher123'
$student = LoginToken 'student' 'student123'
T '三角色登录' ([bool]$admin -and [bool]$teacher -and [bool]$student)

Write-Host "`n=== 1. 管理员退出答题（只留学生可作答） ===" -ForegroundColor Cyan
$r = Http 'POST' '/exam/answer/start/1' $admin
T 'admin start 被拒 403（HTTP 200 + body.code=403）' ($r.Code -eq 403) ("http={0} code={1} msg={2}" -f $r.Status, $r.Code, $r.Msg)
$r = Http 'POST' '/exam/answer/save' $admin '{"recordId":1,"subjectId":1,"type":0,"answer":"A"}'
T 'admin save 被拒 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)
$r = Http 'POST' '/exam/answer/submit/999999' $admin
T 'admin submit 被拒 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)
$r = Http 'POST' '/exam/answer/start/1' $teacher
T 'teacher start 仍被拒 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)
$r = Http 'POST' '/exam/answer/start/1' $student
T 'student start 仍允许 200' ($r.Code -eq 200 -and $r.Json.data.recordId -gt 0) ("code={0} recordId={1}" -f $r.Code, $r.Json.data.recordId)

Write-Host "`n=== 2. 乱码测试卷清理 ===" -ForegroundColor Cyan
$badDb = [int](Sql "SELECT COUNT(*) FROM exam_examination WHERE is_deleted=0 AND examination_name LIKE '%?%'" 'kxm_exam' | Select-Object -First 1)
T '库里未删除试卷不含乱码名（无 ? 字符）' ($badDb -eq 0) ("bad={0}" -f $badDb)
$pg = Http 'GET' '/exam/paper/page?pageNum=1&pageSize=100' $teacher
$names = @()
if ($pg.Json -and $pg.Json.data -and $pg.Json.data.list) { $names = @($pg.Json.data.list | ForEach-Object { [string]$_.examinationName }) }
$badNames = @($names | Where-Object { $_ -match '\?' })
T '教师试卷接口返回的试卷名无乱码' ($pg.Code -eq 200 -and $badNames.Count -eq 0) ("total={0} bad={1}" -f $names.Count, ($badNames -join '|'))

Write-Host "`n=== 3. 知识库任务监控：每课件仅最新一条 & 不含已删除课件 ===" -ForegroundColor Cyan
$tk = Http 'GET' '/course/material/task/page?pageNum=1&pageSize=50' $admin
$list = @()
if ($tk.Json -and $tk.Json.data -and $tk.Json.data.list) { $list = @($tk.Json.data.list) }
$ids = @($list | ForEach-Object { [long]$_.id })
$uniq = @($ids | Select-Object -Unique)
T 'admin 任务列表 200 且有数据' ($tk.Code -eq 200 -and $list.Count -ge 1) ("code={0} rows={1} total={2}" -f $tk.Code, $list.Count, $tk.Json.data.total)
T '同一课件只出现最新一条（materialId 不重复）' ($ids.Count -eq $uniq.Count) ("rows={0} uniq={1} ids={2}" -f $ids.Count, $uniq.Count, ($ids -join ','))

$deletedIds = @(Sql "SELECT id FROM course_material WHERE is_deleted=1" | ForEach-Object { [long]$_ })
$leak = @($ids | Where-Object { $deletedIds -contains $_ })
T '列表不含已删除课件的任务' ($leak.Count -eq 0) ("deleted={0} leak={1}" -f ($deletedIds -join ','), ($leak -join ','))

$expectTotal = [int](Sql "SELECT COUNT(DISTINCT t.material_id) FROM kb_task t JOIN course_material m ON m.id=t.material_id WHERE m.is_deleted=0" | Select-Object -First 1)
T 'total 等于有效课件的去重数量' ([int]$tk.Json.data.total -eq $expectTotal) ("total={0} expect={1}" -f $tk.Json.data.total, $expectTotal)

foreach ($row in $list) {
    $mx = [long](Sql ("SELECT IFNULL(MAX(id),0) FROM kb_task WHERE material_id={0}" -f [long]$row.id) | Select-Object -First 1)
    T ("课件 #{0} 展示的是最新任务 taskId={1}" -f $row.id, $mx) ([long]$row.taskId -eq $mx) ("taskId={0} expect={1}" -f $row.taskId, $mx)
}

$r = Http 'GET' '/course/material/task/page?pageNum=1&pageSize=10' $student
T 'student 查任务监控被拒 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

$r = Http 'GET' '/course/material/task/page?pageNum=1&pageSize=10&status=SUCCESS' $admin
$okOnly = $true
if ($r.Json -and $r.Json.data -and $r.Json.data.list) { $okOnly = @($r.Json.data.list | Where-Object { $_.status -ne 'SUCCESS' }).Count -eq 0 }
T 'status=SUCCESS 过滤只返回成功任务' ($r.Code -eq 200 -and $okOnly) ("code={0} rows={1}" -f $r.Code, $r.Json.data.total)

Write-Host "`n=== 清理本脚本产生的未交卷作答 ===" -ForegroundColor DarkGray
$null = Sql "DELETE a FROM exam_answer a JOIN exam_examination_record r ON a.exam_record_id=r.id WHERE r.user_id=5 AND r.examination_id=1 AND r.submit_status=0; DELETE FROM exam_examination_record WHERE user_id=5 AND examination_id=1 AND submit_status=0;" 'kxm_exam'

Write-Host ""
Write-Host ("结果：PASS={0}  FAIL={1}" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { exit 1 }