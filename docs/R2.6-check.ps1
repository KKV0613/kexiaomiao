# R2.6 验收（接口层）：学期起始日配置
#   1) 列表读取（管理员/教师/学生都可读）
#   2) 仅管理员可写（学生/教师 PUT 被拒；非法学期格式 / 缺起始日被拒）
#   3) upsert：同 term 不产生重复行
#   4) 第几周按配置计算：把 2026-2027-1 起始日改成「让本周成为第 17 周」，提醒扫描对 1-16 周的课不再匹配（sent=0），
#      currentWeek 返回 17；还原成 2026-09-01 后 currentWeek 回到 16
#   5) 删除：临时学期可删、删不存在的返回业务错误
# 用法：pwsh -NoProfile -File docs\R2.6-check.ps1
$ErrorActionPreference = 'Stop'
$gw = 'http://127.0.0.1:8899/api'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$utf8NoBom = New-Object Text.UTF8Encoding $false
$pass = 0; $fail = 0
$tempTerm = '2099-2100-1'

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

function Find-Config([string]$token, [string]$term) {
    $r = Http 'GET' '/course/term-config/list' $token
    if (-not $r.Json -or -not $r.Json.data) { return $null }
    $hit = @($r.Json.data | Where-Object { $_.term -eq $term })
    if ($hit.Count -eq 0) { return $null }
    return $hit[0]
}

$today = Get-Date
$todayStr = $today.ToString('yyyy-MM-dd')
$dowOffset = (([int]$today.DayOfWeek) + 6) % 7      # 周一=0
$thisMon = $today.AddDays(-$dowOffset)
$week17Mon = $thisMon.AddDays(-112)                  # 让本周成为第 17 周
$prevDay = $today.AddDays(-1).ToString('yyyy-MM-dd')

$origStart = '2026-09-01'
$origRemark = '2026 秋季学期（默认 9 月 1 日开学）'

function Restore {
    try { Sql "UPDATE kxm_course.course_term_config SET start_date='$origStart', remark='$origRemark' WHERE term='2026-2027-1'" | Out-Null } catch { }
    try { Sql "DELETE FROM kxm_course.course_term_config WHERE term='$tempTerm'" | Out-Null } catch { }
    try { Sql "DELETE FROM kxm_course.course_reminder_log WHERE remind_date='$prevDay'" | Out-Null } catch { }
}

try {
    Restore
    $admin = LoginToken 'admin' 'admin123'
    $teacher = LoginToken 'T30101' 'kxm123456'
    $student = LoginToken '23301101' 'kxm123456'
    T 'A0 三个角色登录成功' ($admin -and $teacher -and $student)

    # ================= A. 读取 =================
    $r = Http 'GET' '/course/term-config/list' $admin
    $terms = @($r.Json.data | ForEach-Object { $_.term })
    T 'A1 管理员读取学期配置列表（含 2026-2027-1 / 2026-2027-2）' ($r.Code -eq 200 -and ($terms -contains '2026-2027-1') -and ($terms -contains '2026-2027-2')) ($terms -join ',')
    $c1 = @($r.Json.data | Where-Object { $_.term -eq '2026-2027-1' })[0]
    $expWeek = [math]::Floor(([datetime]$todayStr - [datetime]'2026-08-31').TotalDays / 7) + 1
    T 'A2 2026-2027-1 的 currentWeek 按起始日 2026-09-01 算（本周第 16 周）' ($c1.startDate -eq '2026-09-01' -and $c1.week1Monday -eq '2026-08-31' -and [int]$c1.currentWeek -eq [int]$expWeek) "start=$($c1.startDate) monday=$($c1.week1Monday) week=$($c1.currentWeek) exp=$expWeek"
    $c2 = @($r.Json.data | Where-Object { $_.term -eq '2026-2027-2' })[0]
    T 'A3 2026-2027-2（下学期，还没开学）currentWeek 为 null' ($null -eq $c2.currentWeek) "currentWeek=$($c2.currentWeek)"
    $r = Http 'GET' '/course/term-config/list' $teacher
    T 'A4 教师可读学期配置（200）' ($r.Code -eq 200)
    $r = Http 'GET' '/course/term-config/list' $student
    T 'A5 学生可读学期配置（200）' ($r.Code -eq 200)

    # ================= B. 权限 + 校验 =================
    $body = J @{ term = '2026-2027-1'; startDate = '2026-09-07'; remark = 'x' }
    $r = Http 'PUT' '/course/term-config' $student $body
    T 'B1 学生无权修改学期配置' ($r.Status -eq 403 -or $r.Code -ne 200) "status=$($r.Status) code=$($r.Code)"
    $r = Http 'PUT' '/course/term-config' $teacher $body
    T 'B2 教师无权修改学期配置' ($r.Status -eq 403 -or $r.Code -ne 200) "status=$($r.Status) code=$($r.Code)"
    $r = Http 'PUT' '/course/term-config' $admin (J @{ term = '2026-2027-3'; startDate = '2026-09-01' })
    T 'B3 非法学期格式（2026-2027-3）被拒' ($r.Code -ne 200) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'PUT' '/course/term-config' $admin (J @{ term = '2026-2027-1' })
    T 'B4 缺起始日被拒' ($r.Code -ne 200) "code=$($r.Code) msg=$($r.Msg)"
    $cnt = Sql "SELECT COUNT(*) FROM kxm_course.course_term_config WHERE term='2026-2027-1'"
    T 'B5 被拒请求没有改动原配置（仍为 2026-09-01 且仅 1 行）' (([int]$cnt -eq 1) -and ((Find-Config $admin '2026-2027-1').startDate -eq '2026-09-01')) "rows=$cnt"

    # ================= C. 新增 / upsert / 删除 =================
    $r = Http 'PUT' '/course/term-config' $admin (J @{ term = $tempTerm; startDate = '2099-09-01'; remark = '临时学期' })
    $t1 = $r.Json.data
    $mon = ([datetime]'2099-09-01')
    $expMon = $mon.AddDays(-((([int]$mon.DayOfWeek) + 6) % 7)).ToString('yyyy-MM-dd')
    T 'C1 管理员新增临时学期成功，week1Monday = 该日期所在周的周一' ($r.Code -eq 200 -and $t1.term -eq $tempTerm -and $t1.startDate -eq '2099-09-01' -and $t1.week1Monday -eq $expMon) "monday=$($t1.week1Monday) exp=$expMon"
    $r = Http 'PUT' '/course/term-config' $admin (J @{ term = $tempTerm; startDate = '2098-09-02'; remark = '改一下' })
    $cnt2 = [int](Sql "SELECT COUNT(*) FROM kxm_course.course_term_config WHERE term='$tempTerm'")
    $t2 = Find-Config $admin $tempTerm
    T 'C2 同 term 再次 PUT 为更新（不产生重复行，起始日已改）' ($r.Code -eq 200 -and $cnt2 -eq 1 -and $t2.startDate -eq '2098-09-02') "rows=$cnt2 start=$($t2.startDate)"
    $r = Http 'DELETE' "/course/term-config/$($t2.id)" $admin
    $left = Find-Config $admin $tempTerm
    T 'C3 管理员删除临时学期后列表里不再有它' ($r.Code -eq 200 -and $null -eq $left)
    $r = Http 'DELETE' '/course/term-config/99999999' $admin
    T 'C4 删除不存在的配置返回业务错误（code != 200）' ($r.Code -ne 200) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'DELETE' '/course/term-config/1' $student
    T 'C5 学生无权删除学期配置' ($r.Status -eq 403 -or $r.Code -ne 200) "status=$($r.Status) code=$($r.Code)"

    # ================= D. 提醒按配置算周次 =================
    $logsBefore = [int](Sql "SELECT COUNT(*) FROM kxm_course.course_reminder_log WHERE remind_date='$prevDay'")
    $r = Http 'PUT' '/course/term-config' $admin (J @{ term = '2026-2027-1'; startDate = $week17Mon.ToString('yyyy-MM-dd'); remark = '临时-第17周' })
    T 'D1 把 2026-2027-1 起始日改成让本周为第 17 周' ($r.Code -eq 200 -and [int]$r.Json.data.currentWeek -eq 17) "start=$($week17Mon.ToString('yyyy-MM-dd')) currentWeek=$($r.Json.data.currentWeek)"
    $at = "$prevDay%2010:00"
    $r = Http 'POST' "/course/reminder/run?at=$at&force=true" $admin
    $logsAfter = [int](Sql "SELECT COUNT(*) FROM kxm_course.course_reminder_log WHERE remind_date='$prevDay'")
    $itemCount = 0
    if ($r.Json.data.items) { $itemCount = @($r.Json.data.items).Count }
    T 'D2 第 17 周已超出「1-16周」：提醒扫描不命中（sent=0、items 为空、无新 log）' ($r.Code -eq 200 -and [int]$r.Json.data.sent -eq 0 -and $itemCount -eq 0 -and $logsAfter -eq $logsBefore) "slots=$($r.Json.data.slots) sent=$($r.Json.data.sent) items=$itemCount logs=$logsBefore->$logsAfter"
    $r = Http 'PUT' '/course/term-config' $admin (J @{ term = '2026-2027-1'; startDate = $origStart; remark = $origRemark })
    T 'D3 还原起始日 2026-09-01 后 currentWeek 回到 16' ($r.Code -eq 200 -and [int]$r.Json.data.currentWeek -eq $expWeek) "currentWeek=$($r.Json.data.currentWeek)"
    $r = Http 'GET' '/course/term-config/list' $admin
    $c = @($r.Json.data | Where-Object { $_.term -eq '2026-2027-1' })[0]
    T 'D4 还原后 2026-2027-1 配置内容与初始一致' ($c.startDate -eq '2026-09-01' -and $c.remark -eq $origRemark) "start=$($c.startDate) remark=$($c.remark)"
} catch {
    Write-Host ("[FAIL] 脚本异常：" + $_.Exception.Message) -ForegroundColor Red
    $fail++
} finally {
    Restore
}

Write-Host ""
if ($fail -eq 0) { Write-Host "==== R2.6 接口验收：PASS=$pass FAIL=$fail ====" -ForegroundColor Green }
else { Write-Host "==== R2.6 接口验收：PASS=$pass FAIL=$fail ====" -ForegroundColor Red }
if ($fail -gt 0) { exit 1 }