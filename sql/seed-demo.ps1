# R2 演示数据种子（可重复执行）
# 编号规则：纯数字=学生（23级 + 301计算机学院软件工程 + 班号 + 序号 → 23301101..23301330）；T开头=教师（T+专业码301+序号 → T30101/T30102/T30103）
# 初始密码统一 kxm123456。教师：张三（已有账号 teacher/teacher123 + T30103，id=4）、李四（T30101）、王五（T30102）
# 学生 90 人：23级软件工程1/2/3班 各 30 人；课程 5 门新建 + 已有《数据库》；排课：周一~周五 每天 3 大节（1-2/3-4/5-6，共 6 小节），1-16 周
$ErrorActionPreference = 'Stop'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$hash = '$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem'   # kxm123456
$sb = [System.Text.StringBuilder]::new()
function Add-Sql([string]$s) { [void]$sb.AppendLine($s) }

$cohorts = @(
  @{ no = 1; name = '23级软件工程1班' },
  @{ no = 2; name = '23级软件工程2班' },
  @{ no = 3; name = '23级软件工程3班' }
)

# ---------- 0. 清理旧演示数据 ----------
Add-Sql "-- 清理旧演示数据"
Add-Sql "DELETE FROM kxm_system.sys_user_role WHERE user_id IN (SELECT id FROM kxm_system.sys_user WHERE creator='seed');"
Add-Sql "DELETE FROM kxm_system.sys_user_auths WHERE user_id IN (SELECT id FROM kxm_system.sys_user WHERE creator='seed');"
Add-Sql "DELETE FROM kxm_system.sys_user WHERE creator='seed';"
Add-Sql "UPDATE kxm_system.sys_user SET cohort_id=NULL WHERE cohort_id IN (SELECT id FROM kxm_system.sys_cohort WHERE cohort_name IN ('23级软件工程1班','23级软件工程2班','23级软件工程3班'));"
Add-Sql "DELETE FROM kxm_system.sys_cohort WHERE cohort_name IN ('23级软件工程1班','23级软件工程2班','23级软件工程3班');"
Add-Sql "DELETE FROM kxm_course.course_class_member WHERE course_id IN (SELECT id FROM kxm_course.exam_course WHERE creator='seed');"
Add-Sql "DELETE FROM kxm_course.course_class WHERE course_id IN (SELECT id FROM kxm_course.exam_course WHERE creator='seed');"
Add-Sql "DELETE FROM kxm_course.course_teaching WHERE term='2026-2027-1' AND cohort_name IN ('23级软件工程1班','23级软件工程2班','23级软件工程3班');"
Add-Sql "DELETE FROM kxm_course.exam_course_member WHERE course_id IN (SELECT id FROM kxm_course.exam_course WHERE creator='seed');"
Add-Sql "DELETE FROM kxm_course.exam_course_chapter WHERE course_id IN (SELECT id FROM kxm_course.exam_course WHERE creator='seed');"
Add-Sql "DELETE FROM kxm_course.exam_course WHERE creator='seed';"
# 旧「张老师」改名 张三（保留原账号 teacher/teacher123）
Add-Sql "UPDATE kxm_system.sys_user SET name='张三', college='计算机学院' WHERE id=4;"
Add-Sql "UPDATE kxm_course.exam_course SET teacher='张三' WHERE teacher='张老师';"
Add-Sql "UPDATE kxm_course.course_teaching SET teacher_name='张三' WHERE teacher_name='张老师';"
Add-Sql "DELETE FROM kxm_system.sys_user_auths WHERE identifier='T30103';"
Add-Sql "INSERT INTO kxm_system.sys_user_auths (user_id, identity_type, identifier, credential, creator, create_time, operator, update_time, is_deleted, tenant_code) VALUES (4, 1, 'T30103', '', 'seed', NOW(), 'seed', NOW(), 0, 'gitee');"

# ---------- 1. 行政班 ----------
foreach ($c in $cohorts) {
  Add-Sql "INSERT INTO kxm_system.sys_cohort (cohort_name, grade, major, college, remark, status, creator, create_time, operator, update_time, is_deleted, tenant_code) VALUES ('$($c.name)', '23级', '软件工程', '计算机学院', '演示数据', 0, 'seed', NOW(), 'seed', NOW(), 0, 'gitee');"
  Add-Sql "SET @cohort$($c.no) = LAST_INSERT_ID();"
}

# ---------- 2. 教师（张三=已有 id4；李四 T01001；王五 T01002） ----------
Add-Sql "SET @tZhang = 4;"
$teachers = @(
  @{ var = 'tLiSi';  uname = 'T30101'; name = '李四'; phone = '13800000021' },
  @{ var = 'tWangWu'; uname = 'T30102'; name = '王五'; phone = '13800000022' }
)
foreach ($t in $teachers) {
  Add-Sql "INSERT INTO kxm_system.sys_user (name, phone, status, college, creator, create_time, operator, update_time, is_deleted, tenant_code) VALUES ('$($t.name)', '$($t.phone)', 0, '计算机学院', 'seed', NOW(), 'seed', NOW(), 0, 'gitee');"
  Add-Sql "SET @u = LAST_INSERT_ID(); SET @$($t.var) = @u;"
  Add-Sql "INSERT INTO kxm_system.sys_user_auths (user_id, identity_type, identifier, credential, creator, create_time, operator, update_time, is_deleted, tenant_code) VALUES (@u, 1, '$($t.uname)', '$hash', 'seed', NOW(), 'seed', NOW(), 0, 'gitee');"
  Add-Sql "INSERT INTO kxm_system.sys_user_role (user_id, role_id, creator, create_time, operator, update_time, is_deleted, tenant_code) VALUES (@u, 3, 'seed', NOW(), 'seed', NOW(), 0, 'gitee');"
}
Add-Sql "SET @cDb = (SELECT id FROM kxm_course.exam_course WHERE course_name='数据库' AND is_deleted=0 ORDER BY id LIMIT 1);"
Add-Sql "UPDATE kxm_course.exam_course SET teacher='张三、李四' WHERE id=@cDb;"

# ---------- 3. 学生：3 个班 × 30 人（学号 = 23 + 301 + 班号 + 序号2位） ----------
$surnames = '王李张刘陈杨黄赵吴周徐孙马朱胡郭何高林罗郑梁谢宋唐许韩冯邓曹彭曾萧田董袁潘于蒋蔡余杜叶程苏魏吕丁任沈姚卢姜崔钟谭陆汪范金石廖贾夏韦付方白邹孟熊秦邱江尹薛闫段雷侯龙史陶黎贺顾毛郝龚邵万钱严覃武戴莫孔向汤'.ToCharArray()
$given = @('伟','芳','娜','敏','静','丽','强','磊','军','洋','勇','艳','杰','娟','涛','明','超','霞','平','刚','文','华','晨','宇','浩','欣怡','子涵','雨桐','思远','嘉怡','一鸣','梓涵','俊杰','诗雨','博文','佳琪','宇航','梦瑶','子轩','可馨','俊熙','欣妍','明轩','雅琪','浩然','语嫣','天宇','慧敏')
$usedNames = @{}
Add-Sql "-- 学生 90 人"
for ($ci = 0; $ci -lt $cohorts.Count; $ci++) {
  $no = $cohorts[$ci].no
  for ($seq = 1; $seq -le 30; $seq++) {
    $sid = "23301{0}{1:D2}" -f $no, $seq
    $k = $ci * 100 + $seq
    $sn = $surnames[(($k * 37) % $surnames.Length)]
    $gn = $given[(($k * 19 + 7) % $given.Length)]
    $name = "$sn$gn"
    $try = 0
    while ($usedNames.ContainsKey($name) -and $try -lt 20) {
      $try++
      $sn = $surnames[(($k * 37 + $try * 11) % $surnames.Length)]
      $gn = $given[(($k * 19 + 7 + $try * 3) % $given.Length)]
      $name = "$sn$gn"
    }
    $usedNames[$name] = $true
    Add-Sql "INSERT INTO kxm_system.sys_user (name, status, cohort_id, creator, create_time, operator, update_time, is_deleted, tenant_code) VALUES ('$name', 0, @cohort$no, 'seed', NOW(), 'seed', NOW(), 0, 'gitee');"
    Add-Sql "SET @u = LAST_INSERT_ID();"
    Add-Sql "INSERT INTO kxm_system.sys_user_auths (user_id, identity_type, identifier, credential, creator, create_time, operator, update_time, is_deleted, tenant_code) VALUES (@u, 1, '$sid', '$hash', 'seed', NOW(), 'seed', NOW(), 0, 'gitee');"
    Add-Sql "INSERT INTO kxm_system.sys_user_role (user_id, role_id, creator, create_time, operator, update_time, is_deleted, tenant_code) VALUES (@u, 4, 'seed', NOW(), 'seed', NOW(), 0, 'gitee');"
  }
}

# ---------- 4. 课程（5 门新建，全部已上架；数据库沿用已有 2717） ----------
$courses = @(
  @{ var = 'cJava';  name = 'Java程序设计';  owner = 'tWangWu'; tname = '王五、张三'; desc = 'Java 语法、面向对象、集合与 IO、JDBC 基础。' },
  @{ var = 'cDs';    name = '数据结构';      owner = 'tLiSi';   tname = '李四'; desc = '线性表、栈与队列、树、图、排序与查找。' },
  @{ var = 'cNet';   name = '计算机网络';    owner = 'tZhang';  tname = '张三'; desc = 'OSI 与 TCP/IP 体系、传输层、网络层与应用层。' },
  @{ var = 'cWeb';   name = 'Web前端开发';  owner = 'tLiSi';   tname = '李四'; desc = 'HTML/CSS/JavaScript 与 Vue 基础。' },
  @{ var = 'cOs';    name = '操作系统';      owner = 'tWangWu'; tname = '王五'; desc = '进程与线程、内存管理、文件系统与死锁。' }
)
foreach ($c in $courses) {
  Add-Sql "INSERT INTO kxm_course.exam_course (course_name, college, major, teacher, course_description, creator, create_time, operator, update_time, is_deleted, tenant_code, cate_name, level, sort, course_status, access_type, charge_type, owner_id) VALUES ('$($c.name)', '计算机学院', '软件工程', '$($c.tname)', '$($c.desc)', 'seed', NOW(), 'seed', NOW(), 0, 'gitee', '计算机', 2, 100, 0, 0, 0, @$($c.owner));"
  Add-Sql "SET @$($c.var) = LAST_INSERT_ID();"
}

# ---------- 5. 排课（2026-2027-1）：周一~周五，每天 3 个大节（1-2 / 3-4 / 5-6，共 6 小节），1-16 周 ----------
$db = @{ var = 'cDb'; name = '数据库'; owner = 'tZhang'; tname = '张三' }
$rooms = @{ '数据库' = '教A301'; 'Java程序设计' = '教A302'; '数据结构' = '教A303'; '计算机网络' = '教B201'; 'Web前端开发' = '实验楼C101'; '操作系统' = '教B202' }
$dayNames = @{ 1 = '周一'; 2 = '周二'; 3 = '周三'; 4 = '周四'; 5 = '周五' }
$sections = @('1-2', '3-4', '5-6')
$plan = @{
  1 = @($db, @{ var = 'cJava'; name = 'Java程序设计'; owner = 'tWangWu'; tname = '王五' }, @{ var = 'cDs'; name = '数据结构'; owner = 'tLiSi'; tname = '李四' }, @{ var = 'cNet'; name = '计算机网络'; owner = 'tZhang'; tname = '张三' })
  2 = @($db, @{ var = 'cJava'; name = 'Java程序设计'; owner = 'tWangWu'; tname = '王五' }, @{ var = 'cDs'; name = '数据结构'; owner = 'tLiSi'; tname = '李四' }, @{ var = 'cNet'; name = '计算机网络'; owner = 'tZhang'; tname = '张三' }, @{ var = 'cOs'; name = '操作系统'; owner = 'tWangWu'; tname = '王五' })
  3 = @(@{ var = 'cDb'; name = '数据库'; owner = 'tLiSi'; tname = '李四' }, @{ var = 'cJava'; name = 'Java程序设计'; owner = 'tZhang'; tname = '张三' }, @{ var = 'cDs'; name = '数据结构'; owner = 'tLiSi'; tname = '李四' }, @{ var = 'cWeb'; name = 'Web前端开发'; owner = 'tLiSi'; tname = '李四' }, @{ var = 'cNet'; name = '计算机网络'; owner = 'tZhang'; tname = '张三' }, @{ var = 'cOs'; name = '操作系统'; owner = 'tWangWu'; tname = '王五' })
}
$courseVarByName = @{ '数据库' = 'cDb'; 'Java程序设计' = 'cJava'; '数据结构' = 'cDs'; '计算机网络' = 'cNet'; 'Web前端开发' = 'cWeb'; '操作系统' = 'cOs' }
Add-Sql "-- 排课"
foreach ($c in $cohorts) {
  $no = $c.no
  $list = $plan[$no]
  $slotsByCourse = @{}
  $idx = 0
  for ($d = 1; $d -le 5; $d++) {
    for ($s = 0; $s -lt 3; $s++) {
      $course = $list[$idx % $list.Count]
      $sec = $sections[$s]
      $key = $course.name
      if (-not $slotsByCourse.ContainsKey($key)) { $slotsByCourse[$key] = @() }
      $slotsByCourse[$key] += [pscustomobject]@{ weekday = $d; sections = $sec; weeks = '1-16'; room = $rooms[$key] }
      $idx++
    }
  }
  foreach ($key in $slotsByCourse.Keys) {
    $course = $list | Where-Object { $_.name -eq $key } | Select-Object -First 1
    $slots = $slotsByCourse[$key]
    $descParts = @()
    $jsonParts = @()
    foreach ($sl in $slots) {
      $descParts += ("{0} {1}节" -f $dayNames[$sl.weekday], $sl.sections)
      $jsonParts += ("{{""weekday"":{0},""sections"":""{1}"",""weeks"":""{2}"",""room"":""{3}""}}" -f $sl.weekday, $sl.sections, $sl.weeks, $sl.room)
    }
    $desc = ($descParts -join '、') + " · 1-16周 · " + $rooms[$key]
    $json = '[' + ($jsonParts -join ',') + ']'
    $cv = $courseVarByName[$key]
    Add-Sql "INSERT INTO kxm_course.course_teaching (course_id, course_name, teacher_id, teacher_name, cohort_id, cohort_name, term, schedule_desc, slots_json, status, class_id, creator, create_time, operator, update_time, is_deleted, tenant_code) VALUES (@$cv, '$key', @$($course.owner), '$($course.tname)', @cohort$no, '$($c.name)', '2026-2027-1', '$desc', '$json', 0, NULL, 'seed', NOW(), 'seed', NOW(), 0, 'gitee');"
  }
}

$tmp = Join-Path $env:TEMP 'kxm-seed-demo.sql'
[IO.File]::WriteAllText($tmp, $sb.ToString(), (New-Object Text.UTF8Encoding $false))
Write-Host ("SQL lines: " + $sb.ToString().Split("`n").Count + " -> " + $tmp)
$prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
$out = cmd /c "`"$mysql`" -uroot -p12345 --default-character-set=utf8mb4 < `"$tmp`" 2>&1"
$code = $LASTEXITCODE
$ErrorActionPreference = $prev
Write-Host ("mysql exit=" + $code)
$errs = @($out | Where-Object { "$_" -notmatch 'Using a password' -and "$_".Trim() -ne '' })
if ($errs.Count -gt 0) { $errs | Select-Object -First 10 | ForEach-Object { Write-Host "SQL> $_" } }
exit $code