# R2 验收（接口层）：教师注册/改密、教师可见性、学生课表、教师授课/开班、按行政班入班、学生管理（状态/重置密码）、导入模板
# 用法：pwsh -NoProfile -File docs\R2-check.ps1   （或 powershell -ExecutionPolicy Bypass -File docs\R2-check.ps1）
$ErrorActionPreference = 'Stop'
$gw = 'http://127.0.0.1:8899/api'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$utf8NoBom = New-Object Text.UTF8Encoding $false
$pass = 0; $fail = 0
$runTag = Get-Date -Format 'HHmmss'
$newTid = "T9$runTag"          # 合法教师工号：T + 数字（≥4 位数字）
$newPwd1 = 'r2test123456'
$newPwd2 = 'r2test654321'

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

function LoginToken([string]$u, [string]$p) {
    $r = Http 'POST' '/auth/login' '' (J @{ username = $u; password = $p })
    if ($r.Json -and $r.Json.data) { return [string]$r.Json.data.token }
    return ''
}

function Sql([string]$sql) {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { return (& $mysql -uroot -p12345 --default-character-set=utf8mb4 -N -B -e $sql 2>$null) }
    finally { $ErrorActionPreference = $old }
}

function Cleanup {
    try { Sql "DELETE FROM kxm_course.course_class_member WHERE class_id=44 AND user_id=(SELECT user_id FROM kxm_system.sys_user_auths WHERE identifier='23301102')" | Out-Null } catch { }
    try { Sql "UPDATE kxm_system.sys_user SET status=0 WHERE id=(SELECT user_id FROM kxm_system.sys_user_auths WHERE identifier='23301330')" | Out-Null } catch { }
    try {
        $uid = Sql "SELECT user_id FROM kxm_system.sys_user_auths WHERE identifier='$newTid'"
        if ($uid) {
            Sql "DELETE FROM kxm_system.sys_user_role WHERE user_id=$uid" | Out-Null
            Sql "DELETE FROM kxm_system.sys_user_auths WHERE user_id=$uid" | Out-Null
            Sql "DELETE FROM kxm_system.sys_user WHERE id=$uid" | Out-Null
        }
    } catch { }
}

try {
    Cleanup

    # ================= A. 登录 =================
    $aT = LoginToken 'admin' 'admin123'
    $tT = LoginToken 'T30101' 'kxm123456'
    $s1T = LoginToken '23301101' 'kxm123456'
    $s2T = LoginToken '23301201' 'kxm123456'
    $s3T = LoginToken '23301102' 'kxm123456'
    T 'A1 管理员 admin 登录' ($aT.Length -gt 20)
    T 'A2 教师 T30101（李四）登录' ($tT.Length -gt 20)
    T 'A3 学生 23301101（1班）登录' ($s1T.Length -gt 20)
    T 'A4 学生 23301201（2班）登录' ($s2T.Length -gt 20)

    # ================= B. 教师注册 / 改密 =================
    $r = Http 'POST' '/auth/register' '' (J @{ identifier = '23309999'; name = '测试'; password = 'abc123456'; college = '计算机学院' })
    T 'B1 纯数字（学生格式）自助注册被拒' ($r.Code -ne 200 -and $r.Msg -match '学生') $r.Msg
    $r = Http 'POST' '/auth/register' '' (J @{ identifier = 'X30101'; name = '测试'; password = 'abc123456'; college = '计算机学院' })
    T 'B2 非法前缀工号注册被拒' ($r.Code -ne 200) $r.Msg
    $r = Http 'POST' '/auth/register' '' (J @{ identifier = $newTid; name = 'R2验收老师'; password = $newPwd1; college = '计算机学院' })
    T "B3 合法教师工号 $newTid 注册成功（直接可用）" ($r.Code -eq 200) $r.Msg
    $r = Http 'POST' '/auth/register' '' (J @{ identifier = $newTid; name = 'R2验收老师'; password = $newPwd1; college = '计算机学院' })
    T 'B4 重复工号注册被拒' ($r.Code -ne 200) $r.Msg
    $nT = LoginToken $newTid $newPwd1
    T 'B5 新注册教师可用注册密码登录' ($nT.Length -gt 20)
    $r = Http 'POST' '/auth/password' $nT (J @{ oldPassword = 'wrongpass'; newPassword = $newPwd2 })
    T 'B6 原密码错误时改密被拒' ($r.Code -ne 200) $r.Msg
    $r = Http 'POST' '/auth/password' $nT (J @{ oldPassword = $newPwd1; newPassword = $newPwd2 })
    T 'B7 原密码正确改密成功' ($r.Code -eq 200) $r.Msg
    $oldLogin = LoginToken $newTid $newPwd1
    $newLogin = LoginToken $newTid $newPwd2
    T 'B8 改密后旧密码登录失败' ($oldLogin.Length -eq 0)
    T 'B9 改密后新密码登录成功' ($newLogin.Length -gt 20)
    $r = Http 'POST' '/auth/password' $newLogin (J @{ oldPassword = $newPwd2; newPassword = $newPwd2 })
    T 'B10 新密码与原密码相同被拒' ($r.Code -ne 200) $r.Msg

    # ================= C. 教师可见性 / 我的授课 =================
    $r = Http 'GET' '/course/page?pageNum=1&pageSize=100' $tT
    $names = @($r.Json.data.list | ForEach-Object { [string]$_.courseName })
    $onlyOwn = ($names -contains '数据结构') -and ($names -contains '数据库') -and ($names -contains 'Web前端开发') -and ($names -notcontains '计算机网络') -and ($names -notcontains '操作系统') -and ($names -notcontains 'Java程序设计')
    T 'C1 教师课程广场只看到自己教的课（3 门）' ($r.Code -eq 200 -and [int]$r.Json.data.total -eq 3 -and $onlyOwn) ($names -join ',')
    $r = Http 'GET' '/course/page?pageNum=1&pageSize=100' $s1T
    $snames = @($r.Json.data.list | ForEach-Object { [string]$_.courseName })
    T 'C2 学生课程广场仍可看到已上架课程（含 操作系统/Java程序设计）' ($r.Code -eq 200 -and ($snames -contains '操作系统') -and ($snames -contains 'Java程序设计')) ($snames -join ',')
    $r = Http 'GET' '/course/teaching/page?pageNum=1&pageSize=10' $tT
    T 'C3 教师访问排课全量分页接口被拒（仅管理员）' ($r.Status -eq 403 -or ($r.Code -ne 200)) "status=$($r.Status) code=$($r.Code)"
    $r = Http 'GET' '/course/teaching/mine' $tT
    $mine = @($r.Json.data)
    $allMine = ($mine.Count -gt 0) -and (@($mine | Where-Object { $_.teacherName -ne '李四' }).Count -eq 0)
    $hasOpened = @($mine | Where-Object { $_.classId }).Count -ge 1
    $consistent = @($mine | Where-Object { ($_.status -eq 1 -and -not $_.classId) -or ($_.status -ne 1 -and $_.classId) }).Count -eq 0
    T 'C4 我的授课只返回本人授课（5 条，均为李四）' ($r.Code -eq 200 -and $mine.Count -eq 5 -and $allMine) "count=$($mine.Count)"
    T 'C5 我的授课 status 与 classId 一致（已开班必有 classId、未开班 classId 为空）' ($hasOpened -and $consistent) "opened=$($hasOpened) consistent=$($consistent)"
    T 'C6 我的授课每条含结构化 slots' (@($mine | Where-Object { @($_.slots).Count -eq 0 }).Count -eq 0)

    # ================= D. 学生课表 / 入班边界 =================
    $r = Http 'GET' '/course/teaching/timetable' $s1T
    $timetable = @($r.Json.data)
    $ttNames = @($timetable | ForEach-Object { [string]$_.courseName })
    T 'D1 学生 23301101 课表返回本行政班 4 门排课' ($r.Code -eq 200 -and $timetable.Count -eq 4) ($ttNames -join ',')
    T 'D2 课表每门课都带 slots（weekday/sections/weeks 完整）' (@($timetable | Where-Object { $s = @($_.slots); $s.Count -eq 0 -or -not $s[0].weekday -or -not $s[0].sections -or -not $s[0].weeks }).Count -eq 0)
    T 'D3 课表不含 3 班专属课（操作系统 / Web前端开发）' (($ttNames -notcontains '操作系统') -and ($ttNames -notcontains 'Web前端开发')) ($ttNames -join ',')
    $ds = @($timetable | Where-Object { $_.courseName -eq '数据结构' })[0]
    $db = @($timetable | Where-Object { $_.courseName -eq '数据库' })[0]
    T 'D4 已加入的课（数据结构 1 班）显示 joined=true 且 classId 非空' ($ds.joined -eq $true -and $ds.classId)
    T 'D5 老师未开班的课（数据库）classId 为空且 joined=false' (-not $db.classId -and $db.joined -eq $false)

    $teachDs1 = [int]$ds.id
    $r = Http 'POST' "/course/teaching/$teachDs1/join" $s1T
    T 'D6 已加入的学生重复一键加入被拒' ($r.Code -ne 200) $r.Msg
    $r = Http 'POST' "/course/teaching/$teachDs1/join" $s2T
    T 'D7 2 班学生加入 1 班课程教学班被拒（跨行政班）' ($r.Code -ne 200 -and $r.Msg -match '只对|不是这个班|行政班|不是你们班|不能加入') "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' "/course/teaching/$([int]$db.id)/join" $s1T
    T 'D8 老师未开班时一键加入被拒' ($r.Code -ne 200) $r.Msg

    # 教师取 1 班数据结构教学班的邀请码
    $r = Http 'GET' "/course/$($ds.courseId)/classes" $tT
    $cls = @($r.Json.data | Where-Object { $_.teachingId -eq $teachDs1 -or $_.id -eq $ds.classId })[0]
    T 'D9 教师可查到本课教学班与 8 位邀请码' ($r.Code -eq 200 -and $cls -and ([string]$cls.inviteCode).Length -eq 8) "invite=$($cls.inviteCode)"
    $invite = [string]$cls.inviteCode
    $r = Http 'POST' '/course/class/join' $s2T (J @{ inviteCode = $invite })
    T 'D10 2 班学生用 1 班邀请码入班被拒（只对 1 班有效）' ($r.Code -ne 200 -and $r.Msg -match '只对|23级软件工程1班') "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/course/class/join' $s3T (J @{ inviteCode = $invite })
    T 'D11 1 班学生用同班邀请码入班成功' ($r.Code -eq 200) $r.Msg

    # ================= E. 学生管理（管理员） =================
    $r = Http 'GET' '/system/cohort/student/page?pageNum=1&pageSize=10&keyword=23301330' $aT
    $rows = @($r.Json.data.list)
    $stu = $rows[0]
    T 'E1 学生列表按学号搜索命中且仅 1 条' ($r.Code -eq 200 -and $rows.Count -eq 1 -and $stu.identifier -eq '23301330') "count=$($rows.Count)"
    T 'E2 正常学生 status=0（与前端「正常」一致）' ($stu.status -eq 0) "status=$($stu.status)"
    $uid1330 = [int]$stu.userId
    $r = Http 'PUT' "/system/cohort/student/$uid1330/status" $aT (J @{ status = 1 })
    $loginDisabled = LoginToken '23301330' 'kxm123456'
    T 'E3 禁用学生（status=1）后无法登录' ($r.Code -eq 200 -and $loginDisabled.Length -eq 0)
    $r = Http 'PUT' "/system/cohort/student/$uid1330/status" $aT (J @{ status = 0 })
    $loginEnabled = LoginToken '23301330' 'kxm123456'
    T 'E4 重新启用（status=0）后可登录' ($r.Code -eq 200 -and $loginEnabled.Length -gt 20)
    $r = Http 'POST' "/system/cohort/student/$uid1330/reset-password" $aT
    $loginReset = LoginToken '23301330' 'kxm123456'
    T 'E5 重置密码为初始密码 kxm123456 后可用初始密码登录' ($r.Code -eq 200 -and $loginReset.Length -gt 20) $r.Msg
    $r = Http 'PUT' "/system/cohort/student/$uid1330/status" $s1T (J @{ status = 1 })
    T 'E6 学生无权调用学生状态管理接口' ($r.Status -eq 403 -or $r.Code -ne 200) "status=$($r.Status)"

    # ================= F. 教师导入模板（xlsx 二进制） =================
    $d = Join-Path $env:TEMP "kxm-r2-tpl-$runTag"; New-Item -ItemType Directory -Force -Path $d | Out-Null
    foreach ($tp in @('student', 'teacher', 'teaching')) {
        $f = Join-Path $d "$tp.xlsx"
        $code = & curl.exe -s -o $f -w '%{http_code}' -H "Authorization: Bearer $aT" "$gw/system/cohort/template?type=$tp"
        $len = if (Test-Path $f) { (Get-Item $f).Length } else { 0 }
        $magic = ''
        if ($len -ge 4) { $b = [IO.File]::ReadAllBytes($f); $magic = [Text.Encoding]::ASCII.GetString($b, 0, 2) }
        T "F 模板下载 type=$tp 返回 xlsx（HTTP 200 / PK 头 / >1KB）" ($code -eq '200' -and $len -gt 1000 -and $magic -eq 'PK') "bytes=$len magic=$magic"
    }
    Remove-Item $d -Recurse -Force -ErrorAction SilentlyContinue
} finally {
    Cleanup
}

Write-Host ""
Write-Host ("==== R2 接口验收：PASS={0} FAIL={1} ====" -f $pass, $fail)
exit $(if ($fail -gt 0) { 1 } else { 0 })