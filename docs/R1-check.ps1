# R1 验收（接口层）：教务基础 —— 行政班 / 学生分班 / 排课（授课任务）/ 我的授课 / 学生课表
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File docs\R1-check.ps1
$ErrorActionPreference = 'Stop'
$gw = 'http://127.0.0.1:8899/api'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$utf8NoBom = New-Object Text.UTF8Encoding $false
$pass = 0; $fail = 0
$runTag = Get-Date -Format 'HHmmss'
$coA = "R1-验收行政班A-$runTag"
$coB = "R1-验收行政班B-$runTag"
$coC = "R1-验收行政班C-$runTag"
$coC2 = "R1-验收行政班C改-$runTag"
$cn = "R1-验收课程-$runTag"
$overLong = ('长' * 65)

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
    # 把测试行政班里的学生解绑，再清理 R1- 前缀的排课/课程/行政班
    Sql "UPDATE kxm_system.sys_user SET cohort_id=NULL WHERE cohort_id IN (SELECT id FROM kxm_system.sys_cohort WHERE cohort_name LIKE 'R1-%')" | Out-Null
    Sql "UPDATE kxm_system.sys_user SET cohort_id=NULL WHERE id=5" | Out-Null
    Sql "DELETE FROM kxm_course.course_teaching WHERE course_name LIKE 'R1-%' OR term LIKE 'R1-%'" | Out-Null
    $courseIds = @(Sql "SELECT id FROM kxm_course.exam_course WHERE course_name LIKE 'R1-%'" | Where-Object { $_ })
    foreach ($c in $courseIds) {
        $clsIds = @(Sql "SELECT id FROM kxm_course.course_class WHERE course_id=$c" | Where-Object { $_ })
        foreach ($cl in $clsIds) {
            Sql "DELETE FROM kxm_course.course_class_member WHERE class_id=$cl" | Out-Null
            Sql "DELETE FROM kxm_course.course_class WHERE id=$cl" | Out-Null
        }
        Sql "DELETE FROM kxm_course.exam_course_member WHERE course_id=$c" | Out-Null
        Sql "DELETE FROM kxm_course.exam_course_chapter WHERE course_id=$c" | Out-Null
        Sql "DELETE FROM kxm_course.exam_course WHERE id=$c" | Out-Null
    }
    Sql "DELETE FROM kxm_system.sys_cohort WHERE cohort_name LIKE 'R1-%'" | Out-Null
}

function CohortPage([string]$token, [string]$kw) {
    $r = Http 'GET' "/system/cohort/page?pageNum=1&pageSize=100&keyword=$([uri]::EscapeDataString($kw))" $token
    $list = @(); if ($r.Json -and $r.Json.data -and $r.Json.data.list) { $list = @($r.Json.data.list) }
    return @{ R = $r; List = $list }
}

$admin = LoginToken 'admin' 'admin123'
$teacher = LoginToken 'teacher' 'teacher123'
$student = LoginToken 'student' 'student123'
T '三角色登录' ([bool]$admin -and [bool]$teacher -and [bool]$student)

Cleanup
$coAId = 0; $coBId = 0; $coCId = 0; $cid = 0; $t1 = 0; $t2 = 0; $t3 = 0; $stuId = 5

try {
    $me = Http 'GET' '/system/user/me' $student
    if ($me.Json -and $me.Json.data) { $stuId = [long]$me.Json.data.id }

    Write-Host "`n=== 1. 行政班 CRUD + 权限 + 异常 ===" -ForegroundColor Cyan
    $r = Http 'POST' '/system/cohort' $admin (J @{ cohortName = $coA; grade = '23级'; major = '软件技术'; college = '计算机学院' })
    $coAId = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
    T '1 admin 建行政班 A → 200 返回 id 与字段' ($r.Code -eq 200 -and $coAId -gt 0 -and [string]$r.Json.data.cohortName -eq $coA -and [string]$r.Json.data.grade -eq '23级' -and [int]$r.Json.data.studentCount -eq 0) ("code={0} id={1} msg={2}" -f $r.Code, $coAId, $r.Msg)

    $r = Http 'POST' '/system/cohort' $admin (J @{ cohortName = $coB; grade = '23级'; major = '软件技术'; college = '计算机学院' })
    $coBId = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
    T '2 admin 建行政班 B → 200' ($r.Code -eq 200 -and $coBId -gt 0) ("id={0}" -f $coBId)

    $r = Http 'POST' '/system/cohort' $admin (J @{ cohortName = $coA })
    T '3 重复班名 → 1000 行政班名称已存在' ($r.Code -eq 1000 -and $r.Msg -match '已存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' '/system/cohort' $admin (J @{ cohortName = '   ' })
    T '4 空白班名 → 400' ($r.Code -eq 400) ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' '/system/cohort' $admin (J @{ cohortName = $overLong })
    T '5 班名超 64 字 → 400' ($r.Code -eq 400) ("code={0}" -f $r.Code)

    $r = Http 'POST' '/system/cohort' $teacher (J @{ cohortName = "R1-教师建班-$runTag" })
    T '6 teacher 建行政班 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'POST' '/system/cohort' $student (J @{ cohortName = "R1-学生建班-$runTag" })
    T '7 student 建行政班 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'POST' '/system/cohort' '' (J @{ cohortName = "R1-匿名建班-$runTag" })
    T '8 未登录建行政班 → 401' ($r.Status -eq 401) ("http={0}" -f $r.Status)

    $cp = CohortPage $admin "$runTag"
    $hitA = @($cp.List | Where-Object { $_.id -eq $coAId })
    T '9 行政班分页关键词命中 A（含 grade/major/college/studentCount）' ($cp.R.Code -eq 200 -and $hitA.Count -eq 1 -and [string]$hitA[0].major -eq '软件技术' -and [string]$hitA[0].college -eq '计算机学院' -and $hitA[0].PSObject.Properties['studentCount']) ("hit={0}" -f $hitA.Count)

    $r = Http 'GET' '/system/cohort/list' $admin
    $inList = @($r.Json.data | Where-Object { $_.id -eq $coAId }).Count
    T '10 行政班下拉列表含 A' ($r.Code -eq 200 -and $inList -eq 1) ("hit={0}" -f $inList)

    $r = Http 'GET' '/system/cohort/page?pageNum=1&pageSize=10' $teacher
    T '11 teacher 看行政班分页 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'POST' '/system/cohort' $admin (J @{ cohortName = $coC })
    $coCId = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
    $r = Http 'PUT' "/system/cohort/$coCId" $admin (J @{ cohortName = $coC2; grade = '24级'; major = '大数据'; college = '计算机学院' })
    T '12 admin 编辑行政班 C→C2 → 200 且字段更新' ($r.Code -eq 200 -and [string]$r.Json.data.cohortName -eq $coC2 -and [string]$r.Json.data.grade -eq '24级') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $cp2 = CohortPage $admin $coC2
    T '13 改名后按新名可查到、按旧名查不到' (@($cp2.List | Where-Object { $_.id -eq $coCId }).Count -eq 1 -and @((CohortPage $admin $coC).List | Where-Object { $_.id -eq $coCId }).Count -eq 0)

    $r = Http 'PUT' "/system/cohort/$coCId" $admin (J @{ cohortName = $coA })
    T '14 编辑成已存在的班名 → 1000 已存在' ($r.Code -eq 1000 -and $r.Msg -match '已存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'PUT' "/system/cohort/$coCId" $admin (J @{ cohortName = '   ' })
    T '15 编辑成空白班名 → 400' ($r.Code -eq 400) ("code={0}" -f $r.Code)

    $r = Http 'PUT' '/system/cohort/99999999' $admin (J @{ cohortName = "R1-不存在-$runTag" })
    T '16 编辑不存在的行政班 → 1000 行政班不存在' ($r.Code -eq 1000 -and $r.Msg -match '行政班不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'PUT' "/system/cohort/$coCId" $teacher (J @{ cohortName = $coC2 })
    T '17 teacher 编辑行政班 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'DELETE' "/system/cohort/$coCId" $admin
    T '18 删除空行政班 → 200' ($r.Code -eq 200) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    T '19 删除后分页不再出现' (@((CohortPage $admin $coC2).List | Where-Object { $_.id -eq $coCId }).Count -eq 0)
    $r = Http 'DELETE' "/system/cohort/$coCId" $admin
    T '20 重复删除 → 1000 行政班不存在' ($r.Code -eq 1000 -and $r.Msg -match '行政班不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'DELETE' "/system/cohort/$coAId" $student
    T '21 student 删除行政班 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    Write-Host "`n=== 2. 学生分班 ===" -ForegroundColor Cyan
    $r = Http 'GET' "/system/cohort/student/page?pageNum=1&pageSize=100&keyword=$([uri]::EscapeDataString('李'))" $admin
    $stuRow = @(); if ($r.Json -and $r.Json.data -and $r.Json.data.list) { $stuRow = @($r.Json.data.list | Where-Object { [long]$_.userId -eq $stuId }) }
    T '22 学生分页可查（李同学，含 userId/name/cohortId）' ($r.Code -eq 200 -and $stuRow.Count -eq 1 -and $stuRow[0].PSObject.Properties['cohortId'] -ne $null) ("hit={0}" -f $stuRow.Count)

    $r = Http 'GET' '/system/cohort/teachers' $admin
    $tr = @(); if ($r.Json -and $r.Json.data) { $tr = @($r.Json.data | Where-Object { [string]$_.name -match '张三' }) }
    T '23 教师下拉列表含 张三' ($r.Code -eq 200 -and $tr.Count -ge 1) ("n={0}" -f $tr.Count)

    $r = Http 'PUT' '/system/cohort/assign' $admin (J @{ userId = $stuId; cohortId = $coAId })
    T '24 admin 把学生分进行政班 A → 200' ($r.Code -eq 200) ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'GET' "/system/cohort/student/page?pageNum=1&pageSize=100&keyword=$([uri]::EscapeDataString('李'))" $admin
    $stuRow = @(); if ($r.Json -and $r.Json.data -and $r.Json.data.list) { $stuRow = @($r.Json.data.list | Where-Object { [long]$_.userId -eq $stuId }) }
    T '25 分班后学生列表显示 cohortId=coA、cohortName=班名' ($stuRow.Count -eq 1 -and [long]$stuRow[0].cohortId -eq $coAId -and [string]$stuRow[0].cohortName -eq $coA) ("cohortId={0} name={1}" -f $stuRow[0].cohortId, $stuRow[0].cohortName)

    $r = Http 'GET' "/system/cohort/$coAId/students" $admin
    $ids = @(); if ($r.Json -and $r.Json.data) { $ids = @($r.Json.data | ForEach-Object { [long]$_.userId }) }
    T '26 行政班成员列表含该学生' ($r.Code -eq 200 -and ($ids -contains $stuId)) ("ids={0}" -f ($ids -join ','))

    $r = Http 'GET' "/system/cohort/$coAId/students" $teacher
    T '27 teacher 看行政班成员 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'GET' "/system/cohort/student/page?pageNum=1&pageSize=100" $teacher
    T '28 teacher 看学生分页 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'PUT' '/system/cohort/assign' $admin (J @{ userId = $stuId; cohortId = 99999999 })
    T '29 分到不存在的行政班 → 1000 行政班不存在' ($r.Code -eq 1000 -and $r.Msg -match '行政班不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'PUT' '/system/cohort/assign' $admin (J @{ userId = 4; cohortId = $coAId })
    T '30 给教师账号分班 → 1000 学生不存在' ($r.Code -eq 1000 -and $r.Msg -match '学生不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'PUT' '/system/cohort/assign' $admin (J @{ userId = 99999999; cohortId = $coAId })
    T '31 给不存在用户分班 → 1000 学生不存在' ($r.Code -eq 1000 -and $r.Msg -match '学生不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'PUT' '/system/cohort/assign' $teacher (J @{ userId = $stuId; cohortId = $coAId })
    T '32 teacher 分班 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'DELETE' "/system/cohort/$coAId" $admin
    T '33 删除还有学生的行政班 → 1000 不能删除' ($r.Code -eq 1000 -and $r.Msg -match '不能删除') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'PUT' '/system/cohort/assign' $admin (J @{ userId = $stuId; cohortId = $null })
    $q = Http 'GET' "/system/cohort/student/page?pageNum=1&pageSize=100&keyword=$([uri]::EscapeDataString('李'))" $admin
    $row2 = @($q.Json.data.list | Where-Object { [long]$_.userId -eq $stuId })
    T '34 cohortId=null 移出行政班 → 学生 cohortId 回空' ($r.Code -eq 200 -and $row2.Count -eq 1 -and ($null -eq $row2[0].cohortId -or [string]$row2[0].cohortId -eq '')) ("code={0}" -f $r.Code)

    $r = Http 'PUT' '/system/cohort/assign' $admin (J @{ userId = $stuId; cohortId = $coAId })
    T '35 重新分进行政班 A → 200' ($r.Code -eq 200) ("code={0}" -f $r.Code)

    Write-Host "`n=== 3. 排课（授课任务）===" -ForegroundColor Cyan
    $r = Http 'POST' '/course' $teacher (J @{ courseName = $cn; cateName = '计算机'; level = 2; teacher = '张三'; courseDescription = 'R1 验收课程' })
    $cid = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    T '36 准备：teacher 建课程' ($r.Code -eq 200 -and $cid -gt 0) ("cid={0}" -f $cid)

    $r = Http 'POST' '/course/teaching' $admin (J @{ courseId = $cid; teacherId = 4; cohortId = $coAId; term = '2026-2027-1'; scheduleDesc = '周一 1-2 节 · 教A301' })
    $t1 = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
    $d = $r.Json.data
    T '37 admin 排课 → 200 返回 id + 课程/教师/行政班名快照 + status=0 + classId 空' ($r.Code -eq 200 -and $t1 -gt 0 -and [string]$d.courseName -eq $cn -and [string]$d.teacherName -eq '张三' -and [string]$d.cohortName -eq $coA -and [int]$d.status -eq 0 -and ($null -eq $d.classId)) ("code={0} id={1} t={2} c={3} msg={4}" -f $r.Code, $t1, $d.teacherName, $d.cohortName, $r.Msg)

    $r = Http 'POST' '/course/teaching' $admin (J @{ courseId = $cid; teacherId = 4; cohortId = $coAId; term = '2026-2027-1'; scheduleDesc = '周几都行' })
    T '38 同课程同行政班同学期重复排课 → 1000 已排过课' ($r.Code -eq 1000 -and $r.Msg -match '已排过课') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' '/course/teaching' $admin (J @{ courseId = $cid; teacherId = 4; cohortId = $coAId; term = '2026-2027-2'; scheduleDesc = '周二 3-4 节 · 教A302' })
    $t2 = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
    T '39 同一课程同班换学期再排 → 200' ($r.Code -eq 200 -and $t2 -gt 0) ("id={0}" -f $t2)

    $r = Http 'POST' '/course/teaching' $admin (J @{ courseId = $cid; teacherId = 4; cohortId = $coBId; term = '2026-2027-1'; scheduleDesc = '周四 5-6 节 · 教B101' })
    $t3 = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
    T '40 同课程换行政班 B 排课 → 200' ($r.Code -eq 200 -and $t3 -gt 0) ("id={0}" -f $t3)

    $r = Http 'POST' '/course/teaching' $admin (J @{ courseId = $cid; teacherId = 4; cohortId = $coAId; term = '   ' })
    T '41 学期空白 → 400' ($r.Code -eq 400) ("code={0}" -f $r.Code)

    $r = Http 'POST' '/course/teaching' $admin (J @{ courseId = 99999999; teacherId = 4; cohortId = $coAId; term = '2026-2027-1' })
    T '42 不存在的课程 → 1000 课程不存在' ($r.Code -eq 1000 -and $r.Msg -match '课程不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' '/course/teaching' $admin (J @{ courseId = $cid; teacherId = $stuId; cohortId = $coAId; term = '2026-2027-1' })
    T '43 教师 id 填成学生 → 1000 教师不存在' ($r.Code -eq 1000 -and $r.Msg -match '教师不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' '/course/teaching' $admin (J @{ courseId = $cid; teacherId = 99999999; cohortId = $coAId; term = '2026-2027-1' })
    T '44 不存在的教师 → 1000 教师不存在' ($r.Code -eq 1000 -and $r.Msg -match '教师不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' '/course/teaching' $admin (J @{ courseId = $cid; teacherId = 4; cohortId = 99999999; term = '2026-2027-1' })
    T '45 不存在的行政班 → 1000 行政班不存在' ($r.Code -eq 1000 -and $r.Msg -match '行政班不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' '/course/teaching' $teacher (J @{ courseId = $cid; teacherId = 4; cohortId = $coAId; term = '2026-2027-1' })
    T '46 teacher 调排课接口 → 403（仅管理员）' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'POST' '/course/teaching' $student (J @{ courseId = $cid; teacherId = 4; cohortId = $coAId; term = '2026-2027-1' })
    T '47 student 调排课接口 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'POST' '/course/teaching' '' (J @{ courseId = $cid; teacherId = 4; cohortId = $coAId; term = '2026-2027-1' })
    T '48 未登录调排课接口 → 401' ($r.Status -eq 401) ("http={0}" -f $r.Status)

    $r = Http 'GET' "/course/teaching/page?pageNum=1&pageSize=100&keyword=$([uri]::EscapeDataString($runTag))" $admin
    $tl = @(); if ($r.Json -and $r.Json.data -and $r.Json.data.list) { $tl = @($r.Json.data.list) }
    $tids = @($tl | ForEach-Object { [long]$_.id })
    T '49 排课分页（admin）含 t1/t2/t3 且带课程/教师/行政班名' ($r.Code -eq 200 -and ($tids -contains $t1) -and ($tids -contains $t2) -and ($tids -contains $t3) -and [string]$tl[0].courseName -eq $cn) ("n={0} ids={1}" -f $tl.Count, ($tids -join ','))

    $r = Http 'GET' '/course/teaching/page?pageNum=1&pageSize=10' $teacher
    T '50 teacher 看排课分页 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'PUT' "/course/teaching/$t1" $admin (J @{ scheduleDesc = '周三 3-4 节 · 教B202'; term = '2026-2027-1' })
    T '51 admin 改上课时间地点 → 200 且读回一致' ($r.Code -eq 200 -and [string]$r.Json.data.scheduleDesc -eq '周三 3-4 节 · 教B202') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'PUT' "/course/teaching/$t2" $admin (J @{ term = '2026-2027-1' })
    T '52 改学期撞上已有排课 → 1000 已排过课' ($r.Code -eq 1000 -and $r.Msg -match '已排过课') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'PUT' "/course/teaching/$t2" $admin (J @{ term = '   ' })
    T '53 改学期为空白 → 400' ($r.Code -eq 400) ("code={0}" -f $r.Code)

    $r = Http 'PUT' '/course/teaching/99999999' $admin (J @{ scheduleDesc = 'x' })
    T '54 编辑不存在的排课 → 1000 排课不存在' ($r.Code -eq 1000 -and $r.Msg -match '排课不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'PUT' "/course/teaching/$t1" $teacher (J @{ scheduleDesc = 'x' })
    T '55 teacher 编辑排课 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    Write-Host "`n=== 4. 我的授课 / 学生课表 / 删除 ===" -ForegroundColor Cyan
    $r = Http 'GET' '/course/teaching/mine' $teacher
    $mine = @(); if ($r.Json -and $r.Json.data) { $mine = @($r.Json.data | ForEach-Object { [long]$_.id }) }
    T '56 teacher「我的授课」含 t1/t2/t3' ($r.Code -eq 200 -and ($mine -contains $t1) -and ($mine -contains $t2) -and ($mine -contains $t3)) ("n={0}" -f $mine.Count)

    $r = Http 'GET' '/course/teaching/mine' $student
    T '57 student 调我的授课 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'GET' '/course/teaching/timetable' $student
    $tt = @(); if ($r.Json -and $r.Json.data) { $tt = @($r.Json.data) }
    $ttIds = @($tt | ForEach-Object { [long]$_.id })
    $row1 = @($tt | Where-Object { [long]$_.id -eq $t1 })
    T '58 学生课表含本班排课 t1（课程/教师/时间/未开课/未加入）' ($r.Code -eq 200 -and ($ttIds -contains $t1) -and $row1.Count -eq 1 -and [string]$row1[0].courseName -eq $cn -and [string]$row1[0].teacherName -eq '张三' -and [string]$row1[0].scheduleDesc -eq '周三 3-4 节 · 教B202' -and [int]$row1[0].status -eq 0 -and $row1[0].joined -eq $false) ("n={0} ids={1}" -f $tt.Count, ($ttIds -join ','))

    T '59 学生课表只含本行政班排课：含 t2、不含别的班 t3' (($ttIds -contains $t2) -and (-not ($ttIds -contains $t3))) ("ids={0}" -f ($ttIds -join ','))

    $r = Http 'GET' '/course/teaching/timetable' $teacher
    T '60 teacher 调学生课表 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'GET' '/course/teaching/timetable' ''
    T '61 未登录调学生课表 → 401' ($r.Status -eq 401) ("http={0}" -f $r.Status)

    $r = Http 'DELETE' "/course/teaching/$t2" $teacher
    T '62 teacher 删除排课 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'DELETE' "/course/teaching/$t2" $admin
    T '63 admin 删除排课 t2 → 200' ($r.Code -eq 200) ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'GET' "/course/teaching/page?pageNum=1&pageSize=100&keyword=$([uri]::EscapeDataString($runTag))" $admin
    $tids2 = @($r.Json.data.list | ForEach-Object { [long]$_.id })
    T '64 删除后分页不含 t2、仍含 t1' ((-not ($tids2 -contains $t2)) -and ($tids2 -contains $t1))

    $r = Http 'DELETE' "/course/teaching/$t2" $admin
    T '65 重复删除 → 1000 排课不存在' ($r.Code -eq 1000 -and $r.Msg -match '排课不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    Write-Host "`n=== 5. 学籍展示 /system/user/me（R1.5） ===" -ForegroundColor Cyan
    $r = Http 'GET' '/system/user/me' $student
    $d = $r.Json.data
    T '66 学生已分班：me 带 cohortId/cohortName/grade/major/college' ($r.Code -eq 200 -and [long]$d.cohortId -eq $coAId -and [string]$d.cohortName -eq $coA -and [string]$d.grade -eq '23级' -and [string]$d.major -eq '软件技术' -and [string]$d.college -eq '计算机学院') ("code={0} cohort={1} grade={2} major={3} college={4}" -f $r.Code, $d.cohortName, $d.grade, $d.major, $d.college)

    $r = Http 'GET' '/system/user/me' $teacher
    $d = $r.Json.data
    T '67 教师 me：学籍字段为空、角色仍含 role_teacher' ($r.Code -eq 200 -and $null -eq $d.cohortId -and $null -eq $d.cohortName -and (@($d.roles) -contains 'role_teacher')) ("code={0} cohort={1} roles={2}" -f $r.Code, $d.cohortName, (@($d.roles) -join ','))

    $r = Http 'GET' '/system/user/me' $admin
    $d = $r.Json.data
    T '68 管理员 me：学籍字段为空、角色仍含 role_admin' ($r.Code -eq 200 -and $null -eq $d.cohortId -and ($null -eq $d.cohortName -or [string]$d.cohortName -eq '') -and (@($d.roles) -contains 'role_admin')) ("code={0} cohort={1}" -f $r.Code, $d.cohortName)

    $r = Http 'PUT' '/system/cohort/assign' $admin (J @{ userId = $stuId; cohortId = $null })
    $me2 = Http 'GET' '/system/user/me' $student
    $d2 = $me2.Json.data
    T '69 移出行政班后：me 的 cohortId/cohortName 回空' ($r.Code -eq 200 -and $me2.Code -eq 200 -and $null -eq $d2.cohortId -and ($null -eq $d2.cohortName -or [string]$d2.cohortName -eq '') -and ($null -eq $d2.grade -or [string]$d2.grade -eq '')) ("code={0} cohort={1}" -f $me2.Code, $d2.cohortName)

    $r = Http 'GET' '/system/user/me' ''
    T '70 未登录访问 /system/user/me → 401' ($r.Status -eq 401) ("http={0}" -f $r.Status)
} catch {
    T '脚本执行异常' $false "$($_.Exception.Message)"
} finally {
    Cleanup
}

Write-Host ("`n===== R1 教务基础: PASS={0} FAIL={1} =====" -f $pass, $fail) -ForegroundColor Cyan
if ($fail -gt 0) { exit 1 } else { exit 0 }