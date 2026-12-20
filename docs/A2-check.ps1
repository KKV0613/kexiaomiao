# A2 验收（接口层）：F8 班级 / 邀请码 / 按班发布 / 站内消息
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File docs\A2-check.ps1
$ErrorActionPreference = 'Stop'
$gw = 'http://127.0.0.1:8899/api'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$utf8NoBom = New-Object Text.UTF8Encoding $false
$pass = 0; $fail = 0
$runTag = Get-Date -Format 'HHmmss'
$cn1 = "A2-验收课程1-$runTag"
$cn2 = "A2-验收课程2-$runTag"
$clsAName = "A2-班级A-$runTag"
$clsBName = "A2-班级B-$runTag"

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
function SqlOne([string]$sql) {
    $v = Sql $sql
    $line = @($v | Where-Object { $_ -ne $null -and "$_".Trim() -ne '' }) | Select-Object -First 1
    if ($null -eq $line) { return '0' }
    return "$line".Trim()
}

function Cleanup {
    $paperIds = @(Sql "SELECT id FROM kxm_exam.exam_examination WHERE examination_name LIKE 'A2-%'" | Where-Object { $_ })
    foreach ($p in $paperIds) {
        Sql "DELETE FROM kxm_exam.exam_answer WHERE exam_record_id IN (SELECT id FROM kxm_exam.exam_examination_record WHERE examination_id=$p)" | Out-Null
        Sql "DELETE FROM kxm_exam.exam_examination_record WHERE examination_id=$p" | Out-Null
        Sql "DELETE FROM kxm_exam.exam_examination_subject WHERE examination_id=$p" | Out-Null
        Sql "DELETE FROM kxm_exam.exam_paper_class WHERE examination_id=$p" | Out-Null
        Sql "DELETE FROM kxm_exam.exam_examination WHERE id=$p" | Out-Null
    }
    $courseIds = @(Sql "SELECT id FROM kxm_course.exam_course WHERE course_name LIKE 'A2-%'" | Where-Object { $_ })
    $clsIds = @(Sql "SELECT id FROM kxm_course.course_class WHERE class_name LIKE 'A2-%'" | Where-Object { $_ })
    foreach ($c in $courseIds) {
        $clsIds += @(Sql "SELECT id FROM kxm_course.course_class WHERE course_id=$c" | Where-Object { $_ })
    }
    $clsIds = $clsIds | Select-Object -Unique
    foreach ($c in $clsIds) {
        Sql "DELETE FROM kxm_course.course_class_member WHERE class_id=$c" | Out-Null
        Sql "DELETE FROM kxm_course.course_class WHERE id=$c" | Out-Null
    }
    foreach ($c in $courseIds) {
        Sql "DELETE FROM kxm_course.exam_course_member WHERE course_id=$c" | Out-Null
        Sql "DELETE FROM kxm_course.exam_course_chapter WHERE course_id=$c" | Out-Null
        Sql "DELETE FROM kxm_course.exam_course WHERE id=$c" | Out-Null
    }
    $msgIds = @(Sql "SELECT id FROM kxm_system.sys_message WHERE title LIKE '%A2-%'" | Where-Object { $_ })
    foreach ($m in $msgIds) {
        Sql "DELETE FROM kxm_system.sys_message_read WHERE message_id=$m" | Out-Null
        Sql "DELETE FROM kxm_system.sys_message_receiver WHERE message_id=$m" | Out-Null
        Sql "DELETE FROM kxm_system.sys_message WHERE id=$m" | Out-Null
    }
}

function MyClasses([string]$token) {
    $r = Http 'GET' '/course/class/my' $token
    if ($r.Json -and $r.Json.data) { return @($r.Json.data) }
    return @()
}
function PaperPageNames([string]$token) {
    $r = Http 'GET' '/exam/paper/page?pageNum=1&pageSize=100' $token
    $names = @()
    if ($r.Json -and $r.Json.data -and $r.Json.data.list) { $names = @($r.Json.data.list | ForEach-Object { $_.examinationName }) }
    return @{ Names = $names; Code = $r.Code; Status = $r.Status }
}
function MsgPage([string]$token, [string]$unreadOnly = '') {
    $q = '/system/message/page?pageNum=1&pageSize=50'
    if ($unreadOnly -ne '') { $q += "&unreadOnly=$unreadOnly" }
    return Http 'GET' $q $token
}
function UnreadCount([string]$token) {
    $r = Http 'GET' '/system/message/unread-count' $token
    if ($r.Json -and $r.Json.data) { return [int]$r.Json.data.count }
    return -1
}

$admin = LoginToken 'admin' 'admin123'
$teacher = LoginToken 'teacher' 'teacher123'
$student = LoginToken 'student' 'student123'
T '三角色登录' ([bool]$admin -and [bool]$teacher -and [bool]$student)

Cleanup
$cid1 = 0; $cid2 = 0; $clsA = 0; $clsB = 0; $codeA = ''; $codeB = ''; $paper1 = 0; $paper2 = 0; $paperDraft = 0; $msgId = 0

try {
    $me = Http 'GET' '/system/user/me' $student
    $stuId = if ($me.Json -and $me.Json.data) { [long]$me.Json.data.id } else { 0 }
    T '学生身份 userId 可读' ($stuId -gt 0) "stuId=$stuId"

    # 准备：teacher 的两门已上架课程
    $r = Http 'POST' '/course' $teacher (J @{ courseName = $cn1; cateName = '计算机'; level = 2; courseDescription = 'A2 验收' })
    $cid1 = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    $r = Http 'POST' '/course' $teacher (J @{ courseName = $cn2; cateName = '计算机'; level = 2; courseDescription = 'A2 验收' })
    $cid2 = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    $p1 = (Http 'POST' "/course/$cid1/publish" $teacher).Code
    $p2 = (Http 'POST' "/course/$cid2/publish" $teacher).Code
    T '准备：teacher 新建并上架两门课程' ($cid1 -gt 0 -and $cid2 -gt 0 -and $p1 -eq 200 -and $p2 -eq 200) "cid1=$cid1 cid2=$cid2 pub=$p1/$p2"

    Write-Host "`n=== 1. 建班出码：邀请码 8 位、默认 0 成员、归属校验 ===" -ForegroundColor Cyan
    $r = Http 'POST' "/course/$cid1/classes" $teacher (J @{ className = $clsAName })
    $clsA = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
    $codeA = if ($r.Json -and $r.Json.data) { [string]$r.Json.data.inviteCode } else { '' }
    T '1 teacher 建班 → 200 返回 id + 8 位邀请码' ($r.Code -eq 200 -and $clsA -gt 0 -and $codeA -match '^[A-Z2-9]{8}$') ("code={0} id={1} invite={2} msg={3}" -f $r.Code, $clsA, $codeA, $r.Msg)

    $r = Http 'GET' "/course/$cid1/classes" $teacher
    $hit = @()
    if ($r.Json -and $r.Json.data) { $hit = @($r.Json.data | Where-Object { $_.id -eq $clsA }) }
    $ok2 = ($hit.Count -eq 1 -and [int]$hit[0].memberCount -eq 0 -and [long]$hit[0].courseId -eq $cid1 -and [string]$hit[0].className -eq $clsAName)
    T '2 班级列表含新班：memberCount=0、courseId 正确、class_name 一致' $ok2 ("hit={0}" -f $hit.Count)

    $r = Http 'POST' "/course/$cid2/classes" $teacher (J @{ className = $clsBName })
    $clsB = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
    $codeB = if ($r.Json -and $r.Json.data) { [string]$r.Json.data.inviteCode } else { '' }
    T '3 第二门课建班 → 200 且邀请码与第一班不同' ($r.Code -eq 200 -and $clsB -gt 0 -and $codeB -match '^[A-Z2-9]{8}$' -and $codeB -ne $codeA) "clsB=$clsB codeB=$codeB"

    $r = Http 'POST' "/course/$cid1/classes" $student (J @{ className = 'A2-学生建的班' })
    T '4 student 建班 → 403' ($r.Code -eq 403 -and $r.Status -eq 200) ("http={0} code={1}" -f $r.Status, $r.Code)

    $r = Http 'GET' "/course/$cid1/classes"
    T '5 未登录看班级列表 → 401' ($r.Status -eq 401) ("http={0}" -f $r.Status)

    $r = Http 'POST' "/course/$cid1/classes" $teacher (J @{ className = '   ' })
    T '6 班级名空白 → 400' ($r.Code -eq 400) ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $longName = 'A2-' + ('班' * 70)
    $r = Http 'POST' "/course/$cid1/classes" $teacher (J @{ className = $longName })
    T '7 班级名超 64 字 → 400' ($r.Code -eq 400) ("code={0}" -f $r.Code)

    $r = Http 'POST' '/course/99999999/classes' $teacher (J @{ className = 'A2-不存在课程' })
    T '8 给不存在课程建班 → 1000 课程不存在' ($r.Code -eq 1000 -and $r.Msg -match '课程不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' '/course/1/classes' $teacher (J @{ className = 'A2-他人课程' })
    T '9 teacher 给他人课程(示例课程)建班 → 403' ($r.Code -eq 403) ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' "/course/$cid1/classes" $admin (J @{ className = 'A2-管理员建的班' })
    $clsAdmin = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
    T '10 admin 给任意课程建班 → 200' ($r.Code -eq 200 -and $clsAdmin -gt 0) ("code={0} id={1}" -f $r.Code, $clsAdmin)

    Write-Host "`n=== 2. 重置邀请码 / 删除班级 ===" -ForegroundColor Cyan
    $r = Http 'POST' "/course/$cid1/classes/$clsA/reset-code" $teacher
    $codeA2 = if ($r.Json -and $r.Json.data) { [string]$r.Json.data.inviteCode } else { '' }
    T '11 teacher 重置邀请码 → 200，新码 ≠ 旧码且格式正确' ($r.Code -eq 200 -and $codeA2 -match '^[A-Z2-9]{8}$' -and $codeA2 -ne $codeA) "old=$codeA new=$codeA2"
    $r = Http 'POST' '/course/class/join' $student (J @{ inviteCode = $codeA })
    T '12 旧邀请码重置后失效 → 1000 邀请码无效' ($r.Code -eq 1000 -and $r.Msg -match '邀请码无效') ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $codeA = $codeA2

    $r = Http 'POST' "/course/$cid1/classes/$clsA/reset-code" $student
    T '13 student 重置邀请码 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'POST' "/course/$cid1/classes/99999999/reset-code" $teacher
    T '14 重置不存在班级 → 1000 班级不存在' ($r.Code -eq 1000 -and $r.Msg -match '班级不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    # 示例课程(id=1) 下 admin 建一个班，用于"他人课程"越权检查
    $r = Http 'POST' '/course/1/classes' $admin (J @{ className = 'A2-示例课程的班' })
    $clsOth = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
    $r = Http 'DELETE' "/course/1/classes/$clsOth" $teacher
    T '15 teacher 删除他人课程的班级 → 403' ($r.Code -eq 403) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'GET' "/course/class/$clsOth/members" $teacher
    T '16 teacher 看他人课程班级成员 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)
    $r = Http 'DELETE' "/course/1/classes/$clsOth" $admin
    T '17 admin 删除任意班级 → 200' ($r.Code -eq 200) ("code={0}" -f $r.Code)
    $r = Http 'DELETE' "/course/$cid1/classes/$clsAdmin" $admin
    T '18 删除管理员建的班 → 200' ($r.Code -eq 200) ("code={0}" -f $r.Code)
    $r = Http 'DELETE' "/course/$cid1/classes/$clsAdmin" $admin
    T '19 重复删除同一班级 → 1000 班级不存在' ($r.Code -eq 1000 -and $r.Msg -match '班级不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' "/course/$cid1/classes" $teacher (J @{ className = 'A2-临时班' })
    $clsTmp = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
    $codeTmp = if ($r.Json -and $r.Json.data) { [string]$r.Json.data.inviteCode } else { '' }
    $del = (Http 'DELETE' "/course/$cid1/classes/$clsTmp" $teacher).Code
    $r = Http 'POST' '/course/class/join' $student (J @{ inviteCode = $codeTmp })
    T '20 删除班级后其邀请码失效 → 1000 邀请码无效' ($del -eq 200 -and $r.Code -eq 1000 -and $r.Msg -match '邀请码无效') ("del={0} code={1} msg={2}" -f $del, $r.Code, $r.Msg)

    Write-Host "`n=== 3. 学生凭邀请码入班 ===" -ForegroundColor Cyan
    $r = Http 'POST' '/course/class/join' $student (J @{ inviteCode = '   ' })
    T '21 空白邀请码 → 400' ($r.Code -eq 400) ("code={0}" -f $r.Code)

    $r = Http 'POST' '/course/class/join' $student (J @{ inviteCode = 'ZZZZZZZZ' })
    T '22 不存在的邀请码 → 1000 邀请码无效' ($r.Code -eq 1000 -and $r.Msg -match '邀请码无效') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' '/course/class/join' $student (J @{ inviteCode = "  $($codeA.ToLower())  " })
    $jc = $r.Json.data
    T '23 小写+前后空格邀请码容错入班 → 200，返回班级/课程名' ($r.Code -eq 200 -and $jc -and [long]$jc.classId -eq $clsA -and [string]$jc.className -eq $clsAName -and [string]$jc.courseName -eq $cn1) ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $my = MyClasses $student
    $mine = @($my | Where-Object { [long]$_.classId -eq $clsA })
    T '24 学生 my 列表含该班（className/courseName/inviteCode）' ($mine.Count -eq 1 -and [string]$mine[0].className -eq $clsAName -and [string]$mine[0].courseName -eq $cn1 -and [string]$mine[0].inviteCode -eq $codeA) ("count={0}" -f $mine.Count)

    $r = Http 'GET' "/course/class/$clsA/members" $teacher
    $mem = @()
    if ($r.Json -and $r.Json.data) { $mem = @($r.Json.data | Where-Object { [long]$_.userId -eq $stuId }) }
    T '25 教师看成员列表含该学生（带 joinedAt）' ($r.Code -eq 200 -and $mem.Count -eq 1 -and $mem[0].joinedAt) ("code={0} n={1}" -f $r.Code, $mem.Count)

    $r = Http 'POST' '/course/class/join' $student (J @{ inviteCode = $codeA })
    T '26 重复入班 → 1000 你已加入该班级' ($r.Code -eq 1000 -and $r.Msg -match '已加入') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' '/course/class/join' $teacher (J @{ inviteCode = $codeA })
    T '27 teacher 凭码入班 → 403（仅学生）' ($r.Code -eq 403) ("code={0}" -f $r.Code)
    $r = Http 'POST' '/course/class/join' $admin (J @{ inviteCode = $codeA })
    T '28 admin 凭码入班 → 403（仅学生）' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $cm = SqlOne "SELECT COUNT(*) FROM kxm_course.exam_course_member WHERE course_id=$cid1 AND user_id=$stuId AND is_deleted=0"
    T '29 入班同时写入选课关系 exam_course_member' ($cm -match '^\d+$' -and [int]$cm -ge 1) "rows=$cm"

    $r = Http 'GET' '/course/class/my'
    T '30 未登录看我的班级 → 401' ($r.Status -eq 401) ("http={0}" -f $r.Status)

    Write-Host "`n=== 4. 成员管理：越权 / 移除 / 退班 / 重新入班 ===" -ForegroundColor Cyan
    $r = Http 'GET' "/course/class/$clsA/members" $student
    T '31 student 看成员列表 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)
    $r = Http 'DELETE' "/course/class/$clsA/members/$stuId" $student
    T '32 student 移除成员 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)
    $r = Http 'DELETE' "/course/class/$clsA/members/99999999" $teacher
    T '33 移除不存在的成员 → 1000 成员不存在' ($r.Code -eq 1000 -and $r.Msg -match '成员不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'DELETE' "/course/class/$clsA/members/$stuId" $teacher
    T '34 teacher 移除本班成员 → 200' ($r.Code -eq 200) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $my = MyClasses $student
    $still = @($my | Where-Object { [long]$_.classId -eq $clsA }).Count
    $cm2 = SqlOne "SELECT COUNT(*) FROM kxm_course.exam_course_member WHERE course_id=$cid1 AND user_id=$stuId AND is_deleted=0"
    T '35 移除后：学生 my 不含该班、exam_course_member 同步删除' ($still -eq 0 -and [int]$cm2 -eq 0) "still=$still member=$cm2"
    $r = Http 'POST' '/course/class/join' $student (J @{ inviteCode = $codeA })
    T '36 被移除后可凭码重新入班 → 200（成员为物理删除）' ($r.Code -eq 200) ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' "/course/class/$clsA/quit" $student
    $my = MyClasses $student
    $still = @($my | Where-Object { [long]$_.classId -eq $clsA }).Count
    $cm3 = SqlOne "SELECT COUNT(*) FROM kxm_course.exam_course_member WHERE course_id=$cid1 AND user_id=$stuId AND is_deleted=0"
    T '37 student 退出班级 → 200，my 不含、选课关系删除' ($r.Code -eq 200 -and $still -eq 0 -and [int]$cm3 -eq 0) ("code={0} still={1} mem={2}" -f $r.Code, $still, $cm3)
    $r = Http 'POST' "/course/class/$clsA/quit" $student
    T '38 重复退出 → 1000 你不在该班级' ($r.Code -eq 1000 -and $r.Msg -match '不在该班级') ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'POST' "/course/class/$clsA/quit" $teacher
    T '39 teacher 调退出班级 → 403（仅学生）' ($r.Code -eq 403) ("code={0}" -f $r.Code)
    $r = Http 'POST' "/course/class/$clsA/quit" $student
    $r = Http 'POST' '/course/class/join' $student (J @{ inviteCode = $codeA })
    T '40 学生重新入班恢复状态 → 200' ($r.Code -eq 200) ("code={0}" -f $r.Code)

    Write-Host "`n=== 5. 按班发布试卷 ===" -ForegroundColor Cyan
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = "A2-试卷-无课程-$runTag"; durationMinute = 30; randomCount = 1; status = 0 })
    $paperNoCourse = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    $r2 = Http 'POST' "/exam/paper/$paperNoCourse/publish/classes" $teacher (J @{ classIds = @($clsA) })
    T '41 未关联课程的试卷按班发布 → 1000 试卷未关联课程' ($r.Code -eq 200 -and $r2.Code -eq 1000 -and $r2.Msg -match '未关联课程') ("paper={0} code={1} msg={2}" -f $paperNoCourse, $r2.Code, $r2.Msg)

    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = "A2-试卷-一班一卷-$runTag"; durationMinute = 30; randomCount = 2; status = 0; courseId = $cid1 })
    $paper1 = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = "A2-试卷-二班卷-$runTag"; durationMinute = 30; randomCount = 2; status = 0; courseId = $cid2 })
    $paper2 = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = "A2-试卷-草稿-$runTag"; durationMinute = 30; randomCount = 1; status = 0; courseId = $cid1 })
    $paperDraft = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    T '42 准备：新建 3 张草稿卷（paper1 属课程1 / paper2 属课程2 / draft 属课程1）' ($paper1 -gt 0 -and $paper2 -gt 0 -and $paperDraft -gt 0) "p1=$paper1 p2=$paper2 pd=$paperDraft"

    $r = Http 'POST' "/exam/paper/$paper1/publish/classes" $student (J @{ classIds = @($clsA) })
    T '43 student 调按班发布 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    $r = Http 'POST' "/exam/paper/$paper1/publish/classes" '' (J @{ classIds = @($clsA) })
    T '44 未登录调按班发布 → 401' ($r.Status -eq 401 -and $r.Code -ne 200) ("http={0} code={1}" -f $r.Status, $r.Code)

    $r = Http 'POST' "/exam/paper/$paper1/publish/classes" $teacher (J @{ classIds = @() })
    T '45 classIds 为空 → 400' ($r.Code -eq 400) ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' "/exam/paper/99999999/publish/classes" $teacher (J @{ classIds = @($clsA) })
    T '46 不存在的试卷 → 1000 试卷不存在' ($r.Code -eq 1000 -and $r.Msg -match '试卷不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' "/exam/paper/$paper1/publish/classes" $teacher (J @{ classIds = @(99999999) })
    T '47 不存在的班级 → 1000 班级不存在' ($r.Code -eq 1000 -and $r.Msg -match '班级不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' "/exam/paper/$paper1/publish/classes" $teacher (J @{ classIds = @($clsB) })
    T '48 试卷课程1 发到课程2 的班级 → 1000 班级不属于该课程' ($r.Code -eq 1000 -and $r.Msg -match '不属于该课程') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'POST' "/exam/paper/$paper1/publish/classes" $teacher (J @{ classIds = @($clsA) })
    $d = $r.Json.data
    T '49 paper1 按班发布到班级A → 200 {classCount:1, receiverCount:1}' ($r.Code -eq 200 -and $d -and [int]$d.classCount -eq 1 -and [int]$d.receiverCount -eq 1) ("code={0} data={1}" -f $r.Code, $r.Text)
    $st = SqlOne "SELECT status FROM kxm_exam.exam_examination WHERE id=$paper1"
    $pc = SqlOne "SELECT COUNT(*) FROM kxm_exam.exam_paper_class WHERE examination_id=$paper1 AND class_id=$clsA"
    T '50 发布后试卷 status=1，exam_paper_class 有绑定行' ($st -eq '1' -and [int]$pc -eq 1) "status=$st rows=$pc"

    $r = Http 'POST' "/exam/paper/$paper1/publish/classes" $teacher (J @{ classIds = @($clsA) })
    $d = $r.Json.data
    T '51 重复按班发布幂等 → 200 classCount=1, receiverCount=0（不重复发通知）' ($r.Code -eq 200 -and $d -and [int]$d.classCount -eq 1 -and [int]$d.receiverCount -eq 0) ("code={0} data={1}" -f $r.Code, $r.Text)

    $r = Http 'POST' "/exam/paper/$paper2/publish/classes" $teacher (J @{ classIds = @($clsB) })
    $d = $r.Json.data
    T '52 paper2 发布到空班级B → 200 classCount=1, receiverCount=0' ($r.Code -eq 200 -and $d -and [int]$d.classCount -eq 1 -and [int]$d.receiverCount -eq 0) ("code={0} data={1}" -f $r.Code, $r.Text)

    Write-Host "`n=== 6. 学生试卷可见性 + 作答拦截 ===" -ForegroundColor Cyan
    $pp = PaperPageNames $student
    $n1 = "A2-试卷-一班一卷-$runTag"; $n2 = "A2-试卷-二班卷-$runTag"; $nd = "A2-试卷-草稿-$runTag"
    T '53 student 试卷列表含 paper1（发布到其所在班级）' ($pp.Names -contains $n1) ("hit={0}" -f ($pp.Names -contains $n1))
    T '54 student 试卷列表不含 paper2（只发布到别的班）' (-not ($pp.Names -contains $n2)) ("hit={0}" -f ($pp.Names -contains $n2))
    T '55 student 试卷列表不含草稿卷' (-not ($pp.Names -contains $nd)) ("hit={0}" -f ($pp.Names -contains $nd))
    T '56 student 试卷列表仍含示例考试（无班级绑定的已发布卷，兼容旧口径）' ($pp.Names -contains '示例考试') ("names={0}" -f ($pp.Names -join '|'))

    $r = Http 'GET' "/exam/paper/$paper2" $student
    T '57 student 看未发布到本班的试卷 → 403' ($r.Code -eq 403) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'GET' "/exam/paper/$paperDraft" $student
    T '58 student 看草稿卷 → 403' ($r.Code -eq 403) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'POST' "/exam/answer/start/$paper2" $student ''
    T '59 student 开考未发布到本班的试卷 → 403 不能作答' ($r.Code -eq 403) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'POST' "/exam/answer/start/$paper1" $student ''
    $rec = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.recordId } else { 0 }
    T '60 student 开考发布到本班的 paper1 → 200 拿到 recordId' ($r.Code -eq 200 -and $rec -gt 0) ("code={0} rec={1} msg={2}" -f $r.Code, $rec, $r.Msg)

    $tp = PaperPageNames $teacher
    T '61 teacher 试卷列表仍能看到 paper2 与草稿卷（管理端不过滤）' ($tp.Names -contains $n2 -and $tp.Names -contains $nd) ("p2={0} draft={1}" -f ($tp.Names -contains $n2), ($tp.Names -contains $nd))

    Write-Host "`n=== 7. 站内消息：发送 / 未读 / 已读 / 越权 / 幂等 ===" -ForegroundColor Cyan
    $r = MsgPage $student
    $list = @(); if ($r.Json -and $r.Json.data) { $list = @($r.Json.data.list) }
    $m = @($list | Where-Object { [string]$_.title -match [regex]::Escape($n1) })
    if ($m.Count -gt 0) { $msgId = [long]$m[0].id }
    $ok = ($r.Code -eq 200 -and $m.Count -eq 1 -and [string]$m[0].content -match [regex]::Escape($clsAName) -and $m[0].read -eq $false)
    T '62 student 收到 1 条按班发布通知（标题含试卷名、内容含班级名、未读）' $ok ("code={0} total={1} hit={2}" -f $r.Code, $(if ($r.Json -and $r.Json.data) { $r.Json.data.total } else { -1 }), $m.Count)

    $unread1 = UnreadCount $student
    T '63 student 未读数 ≥ 1' ($unread1 -ge 1) "unread=$unread1"

    $r = Http 'PUT' "/system/message/$msgId/read" $student
    $unread2 = UnreadCount $student
    T '64 标已读 → 200，未读数 -1' ($r.Code -eq 200 -and $unread2 -eq ($unread1 - 1)) ("code={0} before={1} after={2}" -f $r.Code, $unread1, $unread2)
    $r = Http 'PUT' "/system/message/$msgId/read" $student
    $unread3 = UnreadCount $student
    T '65 重复标已读 → 200 幂等，未读数不变' ($r.Code -eq 200 -and $unread3 -eq $unread2) ("code={0} after={1}" -f $r.Code, $unread3)

    $r = MsgPage $student 'true'
    $u = @(); if ($r.Json -and $r.Json.data) { $u = @($r.Json.data.list) }
    $hitUnread = @($u | Where-Object { [long]$_.id -eq $msgId }).Count
    $r2 = MsgPage $student 'false'
    $a = @(); if ($r2.Json -and $r2.Json.data) { $a = @($r2.Json.data.list) }
    $hitAll = @($a | Where-Object { [long]$_.id -eq $msgId })
    T '66 unreadOnly=true 不含已读消息；unreadOnly=false 含且 read=true' ($hitUnread -eq 0 -and $hitAll.Count -eq 1 -and $hitAll[0].read -eq $true) ("unreadHit={0} allHit={1}" -f $hitUnread, $hitAll.Count)

    $r = Http 'PUT' "/system/message/$msgId/read" $teacher
    T '67 teacher 标学生的消息已读 → 1000 消息不存在（不是我的）' ($r.Code -eq 1000 -and $r.Msg -match '消息不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'PUT' '/system/message/99999999/read' $student
    T '68 标不存在消息 → 1000 消息不存在' ($r.Code -eq 1000 -and $r.Msg -match '消息不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'GET' '/system/message/page'
    T '69 未登录看消息分页 → 401' ($r.Status -eq 401) ("http={0}" -f $r.Status)
    $r = Http 'GET' '/system/message/unread-count'
    T '70 未登录看未读数 → 401' ($r.Status -eq 401) ("http={0}" -f $r.Status)

    $tr = MsgPage $teacher
    $tl = @(); if ($tr.Json -and $tr.Json.data) { $tl = @($tr.Json.data.list | Where-Object { [string]$_.title -match [regex]::Escape($n1) }) }
    T '71 teacher 的消息列表不含给学生的通知' ($tr.Code -eq 200 -and $tl.Count -eq 0) ("hit={0}" -f $tl.Count)

    $r = Http 'GET' '/system/inner/message/page' $student
    T '72 内部消息接口不经网关暴露（/api/system/inner/** → 404）' ($r.Status -eq 404 -or $r.Code -eq 404) ("http={0} code={1}" -f $r.Status, $r.Code)

    $r = Http 'PUT' '/system/message/read-all' $student
    $unread4 = UnreadCount $student
    T '73 全部已读 → 200，未读数归零' ($r.Code -eq 200 -and $unread4 -eq 0) ("code={0} unread={1}" -f $r.Code, $unread4)

    $r = MsgPage $student
    $tot = if ($r.Json -and $r.Json.data) { [int]$r.Json.data.total } else { -1 }
    T '74 幂等重复发布与空班级发布未产生多余通知（学生消息总数 = 1）' ($tot -eq 1) "total=$tot"
}
finally {
    Write-Host "`n--- 清理测试数据 ---" -ForegroundColor DarkGray
    Cleanup
}

Write-Host ("`n结果：PASS={0}  FAIL={1}" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { exit 1 }