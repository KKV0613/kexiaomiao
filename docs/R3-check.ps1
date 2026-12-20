# R3 验收（接口层）：试卷发布重构（按班发布 + 开考/截止时间窗 + 自动收卷 + 撤回）
#   角色/账号：admin/admin123；李四 T30101（id 401，教 course 2898 数据结构：class 44 有 1 人 / class 45 空班；
#     course 2717 数据库：class 46 空班）；王五 T30102（id 402，无该课）；张三 T30103（id 4，course 2717 owner）；
#     学生 23301101（id 403，在 class 44）；23301301（id 463，23级软件工程3班，未入班）；23301302（id 464，未入班）
#   覆盖：A 新建落草稿/必选课程/只能选自己课程；B 发布校验（权限/非本课程班/非本人教学班/空班/截止时间必填与大小/
#     成功绑定+发消息/追加空班拒/缩短截止拒/延长截止成功）；C 学生可见性与时间窗（未入班不可见/历史无绑定卷不可见不可考/
#     未开始拒考/已截止拒考/超过时长禁止改答案/到截止自动收卷/定时任务自动收卷）；D 撤回（有人开考拒/无人开考可撤/管理员不限）；
#     E 教师只看到自己的卷
# 用法：pwsh -NoProfile -ExecutionPolicy Bypass -File docs\R3-check.ps1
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

function J($obj) { return ($obj | ConvertTo-Json -Compress -Depth 8) }
function Iso([datetime]$dt) { return $dt.ToString('yyyy-MM-ddTHH:mm:ss') }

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
    $o = Sql $sql
    if ($null -eq $o) { return '' }
    $line = @($o -split "`r?`n" | Where-Object { "$_".Trim() -ne '' })
    if ($line.Count -eq 0) { return '' }
    return ("$($line[0])").Trim()
}

# 新建一张草稿卷（randomCount=1）
function NewDraft([string]$token, [string]$name, $courseId, [int]$duration = 60, [int]$maxCnt = 1, $status = 0) {
    $payload = @{ examinationName = $name; durationMinute = $duration; maxExamCnt = $maxCnt; randomCount = 1; status = $status }
    if ($null -ne $courseId) { $payload.courseId = $courseId }
    return Http 'POST' '/exam/paper' $token (J $payload)
}

function PageIds([string]$token) {
    $r = Http 'GET' '/exam/paper/page?pageNum=1&pageSize=100' $token
    if (-not $r.Json -or -not $r.Json.data) { return @() }
    return @($r.Json.data.list | ForEach-Object { [long]$_.id })
}

function PaperStatus([int]$id) { return SqlOne "SELECT status FROM kxm_exam.exam_examination WHERE id=$id AND is_deleted=0" }
function BindCount([int]$id, [int]$classId) { return SqlOne "SELECT COUNT(*) FROM kxm_exam.exam_paper_class WHERE examination_id=$id AND class_id=$classId AND is_deleted=0" }

$created = New-Object System.Collections.ArrayList
function Track($id) { if ($id) { [void]$created.Add([int]$id) } }
$joined463 = $false

function Cleanup {
    try {
        $ids = @($created | Select-Object -Unique)
        if ($ids.Count -gt 0) {
            $in = ($ids -join ',')
            Sql "DELETE a FROM kxm_exam.exam_answer a JOIN kxm_exam.exam_examination_record r ON r.id=a.exam_record_id WHERE r.examination_id IN ($in)" | Out-Null
            Sql "DELETE FROM kxm_exam.exam_examination_record WHERE examination_id IN ($in)" | Out-Null
            Sql "DELETE FROM kxm_exam.exam_paper_class WHERE examination_id IN ($in)" | Out-Null
            Sql "DELETE FROM kxm_exam.exam_examination_subject WHERE examination_id IN ($in)" | Out-Null
            Sql "DELETE FROM kxm_exam.exam_examination WHERE id IN ($in)" | Out-Null
        }
        Sql "DELETE FROM kxm_system.sys_message_receiver WHERE message_id IN (SELECT id FROM kxm_system.sys_message WHERE title LIKE '新测验发布：R3%')" | Out-Null
        Sql "DELETE FROM kxm_system.sys_message_read WHERE message_id IN (SELECT id FROM kxm_system.sys_message WHERE title LIKE '新测验发布：R3%')" | Out-Null
        Sql "DELETE FROM kxm_system.sys_message WHERE title LIKE '新测验发布：R3%'" | Out-Null
        if ($script:joined463) {
            Sql "DELETE FROM kxm_course.course_class_member WHERE class_id=45 AND user_id=463" | Out-Null
            Sql "DELETE FROM kxm_course.exam_course_member WHERE course_id=2898 AND user_id=463" | Out-Null
        }
    } catch { }
}

try {
    Cleanup
    $admin = LoginToken 'admin' 'admin123'
    $lisi = LoginToken 'T30101' 'kxm123456'
    $wangwu = LoginToken 'T30102' 'kxm123456'
    $zhangsan = LoginToken 'teacher' 'teacher123'
    $s403 = LoginToken '23301101' 'kxm123456'
    $s463 = LoginToken '23301301' 'kxm123456'
    $s464 = LoginToken '23301302' 'kxm123456'
    T 'A0 七个账号登录成功' ($admin -and $lisi -and $wangwu -and $zhangsan -and $s403 -and $s463 -and $s464)

    $now = Get-Date
    $st = Iso $now.AddMinutes(-1)
    $et = Iso $now.AddMinutes(30)

    # ================= A. 新建：落草稿 / 课程必填 / 只能选自己课程 =================
    $r = NewDraft $lisi 'R3验收卷-X1' 2898 60 1 1
    $x1 = if ($r.Json -and $r.Json.data) { [int]$r.Json.data } else { 0 }
    Track $x1
    if ($x1 -gt 0) {
        $d = Http 'GET' "/exam/paper/$x1" $lisi
        T 'A1 新建试卷即便传 status=1 也只落草稿（status=0）' ($r.Code -eq 200 -and $x1 -gt 0 -and $d.Code -eq 200 -and [int]$d.Json.data.status -eq 0) "id=$x1 status=$($d.Json.data.status)"
    } else {
        T 'A1 新建试卷即便传 status=1 也只落草稿（status=0）' ($false) "code=$($r.Code) msg=$($r.Msg)"
    }
    $r = NewDraft $lisi 'R3验收卷-无课程' $null
    Track $(if ($r.Json -and $r.Json.data) { [int]$r.Json.data } else { $null })
    T 'A2 未选所属课程被拒（msg 含 课程）' ($r.Code -ne 200 -and $r.Msg -match '课程') "code=$($r.Code) msg=$($r.Msg)"
    $r = NewDraft $wangwu 'R3验收卷-别人课程' 2898
    Track $(if ($r.Json -and $r.Json.data) { [int]$r.Json.data } else { $null })
    T 'A3 王五选李四教的课程 2898 建卷被拒（只能管理自己的课程）' ($r.Code -ne 200 -and $r.Msg -match '课程') "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper' $lisi (J @{ examinationName = 'R3验收卷-无题'; courseId = 2898; durationMinute = 60 })
    T 'A4 一道题都没选被拒' ($r.Code -ne 200 -and $r.Msg -match '题') "code=$($r.Code) msg=$($r.Msg)"
    $r = NewDraft $s403 'R3验收卷-学生' 2898
    T 'A5 学生不能新建试卷' ($r.Status -eq 403 -or $r.Code -ne 200) "status=$($r.Status) code=$($r.Code)"

    # ================= B. 发布校验 =================
    $r = Http 'POST' "/exam/paper/$x1/publish" $s403 (J @{ classIds = @(44); startTime = $st; endTime = $et })
    T 'B1 学生不能发布试卷' ($r.Status -eq 403 -or $r.Code -ne 200) "status=$($r.Status) code=$($r.Code)"
    $r = Http 'POST' "/exam/paper/$x1/publish" $wangwu (J @{ classIds = @(44); startTime = $st; endTime = $et })
    T 'B2 王五不能发布李四的试卷' ($r.Code -ne 200) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' "/exam/paper/$x1/publish" $lisi (J @{ classIds = @(46); startTime = $st; endTime = $et })
    T 'B3 发布到「不属于本课程」的班级（class 46 属数据库）被拒' ($r.Code -ne 200 -and $r.Msg -match '课程') "code=$($r.Code) msg=$($r.Msg)"

    # 张三（course 2717 owner）发自己课程的卷到李四的教学班 class 46 → 非本人教学班
    $r = NewDraft $zhangsan 'R3验收卷-X5' 2717 60 1 0
    $x5 = if ($r.Json -and $r.Json.data) { [int]$r.Json.data } else { 0 }
    Track $x5
    if ($x5 -gt 0) {
        $r = Http 'POST' "/exam/paper/$x5/publish" $zhangsan (J @{ classIds = @(46); startTime = $st; endTime = $et })
        T 'B4 张三把 2717 的卷发到李四的教学班 class 46 被拒（只能发本人教学班）' ($r.Code -ne 200 -and $r.Msg -match '教学班') "code=$($r.Code) msg=$($r.Msg)"
    } else {
        T 'B4 张三把 2717 的卷发到李四的教学班 class 46 被拒（只能发本人教学班）' ($false) "张三建卷失败 code=$($r.Code) msg=$($r.Msg)"
    }

    $r = Http 'POST' "/exam/paper/$x1/publish" $lisi (J @{ classIds = @(45); startTime = $st; endTime = $et })
    T 'B5 李四发布到本人的空班 class 45（0 人）被拒（班级暂无学生）' ($r.Code -ne 200 -and $r.Msg -match '暂无学生') "code=$($r.Code) msg=$($r.Msg) bind=$(BindCount $x1 45)"
    $r = Http 'POST' "/exam/paper/$x1/publish" $lisi (J @{ classIds = @(44); startTime = $st })
    T 'B6 不传截止时间被拒（msg 含 截止）' ($r.Code -ne 200 -and $r.Msg -match '截止') "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' "/exam/paper/$x1/publish" $lisi (J @{ classIds = @(44); startTime = $et; endTime = $st })
    T 'B7 截止时间早于开考时间被拒' ($r.Code -ne 200 -and $r.Msg -match '截止|时间') "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' "/exam/paper/$x1/publish" $lisi (J @{ classIds = @(); startTime = $st; endTime = $et })
    T 'B8 草稿卷不选班级被拒（请选择至少一个班级）' ($r.Code -ne 200 -and $r.Msg -match '班级') "code=$($r.Code) msg=$($r.Msg)"

    # B9 合法发布到 class 44
    $r = Http 'POST' "/exam/paper/$x1/publish" $lisi (J @{ classIds = @(44); startTime = $st; endTime = $et })
    $resp = $r.Json.data
    $rowX1 = SqlOne "SELECT CONCAT(status,'|',DATE_FORMAT(start_time,'%Y-%m-%d %H:%i'),'|',DATE_FORMAT(end_time,'%Y-%m-%d %H:%i')) FROM kxm_exam.exam_examination WHERE id=$x1"
    $bindName = SqlOne "SELECT class_name FROM kxm_exam.exam_paper_class WHERE examination_id=$x1 AND class_id=44 AND is_deleted=0"
    T 'B9 合法发布到 class 44 成功：status=1、写开考/截止时间、写绑定并冗余班级名' ($r.Code -eq 200 -and $resp.classCount -eq 1 -and $resp.receiverCount -eq 1 -and $rowX1 -like '1|*' -and $bindName -like '*数据结构*') "code=$($r.Code) resp=$($r.Text.Substring(0,[Math]::Min(120,$r.Text.Length))) bindName=$bindName"
    $msgHit = SqlOne "SELECT COUNT(*) FROM kxm_system.sys_message m JOIN kxm_system.sys_message_receiver rr ON rr.message_id=m.id WHERE m.title='新测验发布：R3验收卷-X1' AND rr.receiver_id=403"
    T 'B10 班内学生（403）收到站内消息「新测验发布：R3验收卷-X1」' ([int]$msgHit -ge 1) "receiverRows=$msgHit"

    # B11 已发布卷追加空班 45 → 拒
    $r = Http 'POST' "/exam/paper/$x1/publish" $lisi (J @{ classIds = @(45); endTime = $et })
    T 'B11 已发布卷追加空班 45 被拒，且不产生绑定行' ($r.Code -ne 200 -and $r.Msg -match '暂无学生' -and (BindCount $x1 45) -eq '0') "code=$($r.Code) msg=$($r.Msg) bind=$(BindCount $x1 45)"

    # B12 缩短截止时间 → 拒
    $earlier = Iso $now.AddMinutes(10)
    $r = Http 'POST' "/exam/paper/$x1/publish" $lisi (J @{ classIds = @(); endTime = $earlier })
    T 'B12 已发布卷缩短截止时间被拒（只能延长）' ($r.Code -ne 200 -and $r.Msg -match '延长') "code=$($r.Code) msg=$($r.Msg)"

    # B13 延长截止时间（不追加班级）→ 成功且不重复发通知
    $ext = Iso $now.AddMinutes(60)
    $msgBefore = [int](SqlOne "SELECT COUNT(*) FROM kxm_system.sys_message WHERE title='新测验发布：R3验收卷-X1'")
    $r = Http 'POST' "/exam/paper/$x1/publish" $lisi (J @{ classIds = @(); endTime = $ext })
    $newEnd = SqlOne "SELECT DATE_FORMAT(end_time,'%Y-%m-%d %H:%i') FROM kxm_exam.exam_examination WHERE id=$x1"
    $msgAfter = [int](SqlOne "SELECT COUNT(*) FROM kxm_system.sys_message WHERE title='新测验发布：R3验收卷-X1'")
    T 'B13 已发布卷延长截止时间成功（classIds 为空、不重复通知）' ($r.Code -eq 200 -and $newEnd -eq $ext.Substring(0,16).Replace('T',' ') -and $msgAfter -eq $msgBefore) "code=$($r.Code) end=$newEnd exp=$($ext.Substring(0,16).Replace('T',' ')) msg=$msgBefore->$msgAfter"

    # B14 追加新班级（463 先加入 class 45）→ 成功并通知 463
    $r = Http 'POST' '/course/teaching/82/join' $s463
    $script:joined463 = ($r.Code -eq 200)
    T 'B14a 学生 463 一键加入 class 45（23级软件工程3班·数据结构）' ($script:joined463) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' "/exam/paper/$x1/publish" $lisi (J @{ classIds = @(45); endTime = $ext })
    $msg463 = SqlOne "SELECT COUNT(*) FROM kxm_system.sys_message m JOIN kxm_system.sys_message_receiver rr ON rr.message_id=m.id WHERE m.title='新测验发布：R3验收卷-X1' AND rr.receiver_id=463"
    T 'B14b 已发布卷追加班级 45 成功，通知到 463，class_count=2' ($r.Code -eq 200 -and $r.Json.data.classCount -eq 2 -and [int]$r.Json.data.receiverCount -eq 1 -and [int]$msg463 -ge 1) "code=$($r.Code) resp=$($r.Text.Substring(0,[Math]::Min(120,$r.Text.Length))) msg463=$msg463"

    # B15 旧接口 /publish/classes 已废弃（应为 404/405/业务拒绝）
    $r = Http 'POST' "/exam/paper/$x1/publish/classes" $lisi (J @{ classIds = @(44) })
    T 'B15 旧接口 POST /exam/paper/{id}/publish/classes 已下线' ($r.Status -eq 404 -or $r.Code -ne 200) "status=$($r.Status) code=$($r.Code)"

    # ================= C. 学生可见性与时间窗 =================
    $ids403 = PageIds $s403
    $ids464 = PageIds $s464
    $ids463 = PageIds $s463
    T 'C1 在班学生 403 列表出现 X1；未入班 464 列表不出现；追加班级后 463 出现' (($ids403 -contains $x1) -and ($ids464 -notcontains $x1) -and ($ids463 -contains $x1)) "403=$($ids403 -contains $x1) 464=$($ids464 -contains $x1) 463=$($ids463 -contains $x1)"
    $r = Http 'GET' "/exam/paper/$x1" $s403
    T 'C2 在班学生 403 可读卷面（不带答案）' ($r.Code -eq 200 -and $null -eq $r.Json.data.questions[0].answer) "code=$($r.Code)"
    $r = Http 'POST' "/exam/answer/start/$x1" $s464
    T 'C3 未入班学生 464 直接按 id 开考被拒' ($r.Code -ne 200) "code=$($r.Code) msg=$($r.Msg)"

    $idsHist = PageIds $s403
    $r1 = Http 'GET' '/exam/paper/1' $s403
    $r2 = Http 'POST' '/exam/answer/start/1' $s403
    T 'C4 历史无绑定卷（示例考试 id=1）学生列表不出现、不可读卷面、不可开考' (($idsHist -notcontains 1) -and ($r1.Code -ne 200) -and ($r2.Code -ne 200)) "inList=$($idsHist -contains 1) detail=$($r1.Code) start=$($r2.Code)"

    # C5 未到开考时间：X3 start=+1h end=+2h
    $r = NewDraft $lisi 'R3验收卷-X3' 2898 60 1 0
    $x3 = if ($r.Json -and $r.Json.data) { [int]$r.Json.data } else { 0 }
    Track $x3
    $r = Http 'POST' "/exam/paper/$x3/publish" $lisi (J @{ classIds = @(44); startTime = (Iso $now.AddHours(1)); endTime = (Iso $now.AddHours(2)) })
    $ids403 = PageIds $s403
    $r2 = Http 'POST' "/exam/answer/start/$x3" $s403
    T 'C5 未到开考时间：学生列表可见（未开始），开考被拒（测验尚未开始）' ($r.Code -eq 200 -and ($ids403 -contains $x3) -and $r2.Code -ne 200 -and $r2.Msg -match '尚未开始') "pub=$($r.Code) inList=$($ids403 -contains $x3) start=$($r2.Code) msg=$($r2.Msg)"

    # C6 已截止（管理员建卷发 class 44，再用 SQL 把 end_time 调到过去）
    $r = NewDraft $admin 'R3验收卷-X2' 2898 60 1 0
    $x2 = if ($r.Json -and $r.Json.data) { [int]$r.Json.data } else { 0 }
    Track $x2
    $r = Http 'POST' "/exam/paper/$x2/publish" $admin (J @{ classIds = @(44); startTime = $st; endTime = $et })
    T 'C6a 管理员可发布任意班级的卷（不限本人教学班）' ($r.Code -eq 200 -and (BindCount $x2 44) -eq '1') "code=$($r.Code) msg=$($r.Msg)"
    Sql "UPDATE kxm_exam.exam_examination SET end_time = DATE_SUB(NOW(), INTERVAL 1 MINUTE) WHERE id=$x2" | Out-Null
    $r = Http 'POST' "/exam/answer/start/$x2" $s403
    T 'C6b 已过截止时间：开考被拒（测验已截止）' ($r.Code -ne 200 -and $r.Msg -match '已截止') "code=$($r.Code) msg=$($r.Msg)"

    # C7 作答中到达截止 → save 拒绝并自动收卷（X1：403 开考、保存一题，SQL 把 end_time 调到过去，再 save）
    $r = Http 'POST' "/exam/answer/start/$x1" $s403
    $rec403 = if ($r.Json -and $r.Json.data) { [int]$r.Json.data.recordId } else { 0 }
    $q0 = if ($r.Json -and $r.Json.data -and $r.Json.data.questions) { $r.Json.data.questions[0] } else { $null }
    T 'C7a 在班学生在时间窗内开考成功' ($r.Code -eq 200 -and $rec403 -gt 0 -and $null -ne $q0) "code=$($r.Code) recordId=$rec403 msg=$($r.Msg)"
    if ($rec403 -gt 0 -and $q0) {
        $r = Http 'POST' '/exam/answer/save' $s403 (J @{ recordId = $rec403; subjectId = $q0.id; type = $q0.type; answer = 'A' })
        T 'C7b 时间窗内保存答案成功（已保存的答案到点照收）' ($r.Code -eq 200) "code=$($r.Code) msg=$($r.Msg)"
        Sql "UPDATE kxm_exam.exam_examination SET end_time = DATE_SUB(NOW(), INTERVAL 1 MINUTE) WHERE id=$x1" | Out-Null
        $r = Http 'POST' '/exam/answer/save' $s403 (J @{ recordId = $rec403; subjectId = $q0.id; type = $q0.type; answer = 'B' })
        $sub = SqlOne "SELECT submit_status FROM kxm_exam.exam_examination_record WHERE id=$rec403"
        T 'C7c 到截止时间后再保存被拒，且该答卷已自动收卷（submit_status=1）' ($r.Code -ne 200 -and $sub -eq '1') "code=$($r.Code) msg=$($r.Msg) submit_status=$sub"
        $ans = SqlOne "SELECT answer FROM kxm_exam.exam_answer WHERE exam_record_id=$rec403 AND subject_id=$($q0.id) LIMIT 1"
        T 'C7d 自动收卷后答案保持为截止前已保存的 A（未保存的 B 被丢弃）' ($ans -eq 'A') "answer=$ans"
        $r = Http 'POST' "/exam/answer/start/$x1" $s403
        T 'C7e 已自动交卷后再次开考被拒（达到作答次数上限）' ($r.Code -ne 200) "code=$($r.Code) msg=$($r.Msg)"
    } else {
        T 'C7b 时间窗内保存答案成功（已保存的答案到点照收）' ($false) '开考未拿到 recordId/题目'
    }

    # C8 定时任务自动收卷（X4）：403 开考 → SQL 把 end_time 调到过去 → 不调用任何接口，等定时任务（最长 45 秒）
    $r = NewDraft $lisi 'R3验收卷-X4' 2898 60 1 0
    $x4 = if ($r.Json -and $r.Json.data) { [int]$r.Json.data } else { 0 }
    Track $x4
    $r = Http 'POST' "/exam/paper/$x4/publish" $lisi (J @{ classIds = @(44); startTime = $st; endTime = (Iso $now.AddMinutes(20)) })
    $r = Http 'POST' "/exam/answer/start/$x4" $s403
    $recX4 = if ($r.Json -and $r.Json.data) { [int]$r.Json.data.recordId } else { 0 }
    T 'C8a 定时收卷用例：403 开考 X4 成功' ($r.Code -eq 200 -and $recX4 -gt 0) "code=$($r.Code) recordId=$recX4"
    if ($recX4 -gt 0) {
        Sql "UPDATE kxm_exam.exam_examination SET end_time = DATE_SUB(NOW(), INTERVAL 1 MINUTE) WHERE id=$x4" | Out-Null
        $status = '0'
        $deadline = (Get-Date).AddSeconds(45)
        while ((Get-Date) -lt $deadline) {
            Start-Sleep -Seconds 3
            $status = SqlOne "SELECT submit_status FROM kxm_exam.exam_examination_record WHERE id=$recX4"
            if ($status -eq '1') { break }
        }
        T 'C8b 不调用任何接口：定时任务在 45 秒内把超时未交卷的答卷自动收卷（submit_status=1）' ($status -eq '1') "submit_status=$status"
    } else {
        T 'C8b 不调用任何接口：定时任务在 45 秒内把超时未交卷的答卷自动收卷（submit_status=1）' ($false) '未拿到 recordId'
    }

    # C9 超过作答时长禁止改答案（X3 改早开考？用 X4 不适用；用管理员强制把 X4 的 end_time 拉回未来 + 把 record.start_time 改到 2 小时前 → 再次开考并保存）
    $r = NewDraft $lisi 'R3验收卷-X6' 2898 30 0 0
    $x6 = if ($r.Json -and $r.Json.data) { [int]$r.Json.data } else { 0 }
    Track $x6
    $r = Http 'POST' "/exam/paper/$x6/publish" $lisi (J @{ classIds = @(44); startTime = $st; endTime = (Iso $now.AddMinutes(30)) })
    $r = Http 'POST' "/exam/answer/start/$x6" $s403
    $recX6 = if ($r.Json -and $r.Json.data) { [int]$r.Json.data.recordId } else { 0 }
    $q6 = if ($r.Json -and $r.Json.data -and $r.Json.data.questions) { $r.Json.data.questions[0] } else { $null }
    if ($recX6 -gt 0 -and $q6) {
        Sql "UPDATE kxm_exam.exam_examination_record SET start_time = DATE_SUB(NOW(), INTERVAL 2 HOUR) WHERE id=$recX6" | Out-Null
        $r = Http 'POST' '/exam/answer/save' $s403 (J @{ recordId = $recX6; subjectId = $q6.id; type = $q6.type; answer = 'A' })
        T 'C9 超过考试时长（30 分钟）后再保存被拒' ($r.Code -ne 200 -and $r.Msg -match '时长|截止') "code=$($r.Code) msg=$($r.Msg)"
    } else {
        T 'C9 超过考试时长（30 分钟）后再保存被拒' ($false) "开考失败 code=$($r.Code) msg=$($r.Msg)"
    }

    # ================= D. 撤回 =================
    $r = Http 'POST' "/exam/paper/$x1/recall" $lisi (J @{ classId = 44 })
    T 'D1 撤回已有学生开考的班级 44 被拒（该班已有人开考）' ($r.Code -ne 200 -and $r.Msg -match '开考|作答') "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' "/exam/paper/$x1/recall" $lisi (J @{ classId = 45 })
    $b45 = BindCount $x1 45
    $ids463 = PageIds $s463
    $r2 = Http 'POST' "/exam/answer/start/$x1" $s463
    T 'D2 撤回无人开考的班级 45 成功：绑定行失效、463 列表不再出现、开考被拒' ($r.Code -eq 200 -and $b45 -eq '0' -and ($ids463 -notcontains $x1) -and $r2.Code -ne 200) "code=$($r.Code) bind=$b45 inList=$($ids463 -contains $x1) start=$($r2.Code)"
    $r = Http 'POST' "/exam/paper/$x2/recall" $admin (J @{ classId = 44 })
    $b2 = BindCount $x2 44
    $st2 = PaperStatus $x2
    T 'D3 管理员可撤回任意班（X2 无人开考）：撤回后无绑定 → 卷回到草稿 status=0' ($r.Code -eq 200 -and $b2 -eq '0' -and $st2 -eq '0') "code=$($r.Code) bind=$b2 status=$st2"
    $r = Http 'POST' "/exam/paper/$x1/recall" $lisi (J @{ classId = 45 })
    T 'D4 撤回未绑定的班级被拒' ($r.Code -ne 200) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'DELETE' "/exam/paper/$x1" $lisi
    T 'D5 已有作答记录的试卷不能删除' ($r.Code -ne 200 -and $r.Msg -match '作答') "code=$($r.Code) msg=$($r.Msg)"

    # ================= E. 教师只看到自己的卷 =================
    $idsLisi = PageIds $lisi
    $idsWangwu = PageIds $wangwu
    $idsZhangsan = PageIds $zhangsan
    $idsAdmin = PageIds $admin
    T 'E1 李四列表包含自己的卷 X1；王五/张三列表不包含 X1；管理员能看到' (($idsLisi -contains $x1) -and ($idsWangwu -notcontains $x1) -and ($idsZhangsan -notcontains $x1) -and ($idsAdmin -contains $x1)) "lisi=$($idsLisi -contains $x1) wangwu=$($idsWangwu -contains $x1) zhangsan=$($idsZhangsan -contains $x1) admin=$($idsAdmin -contains $x1)"
    $r = Http 'GET' "/exam/paper/$x1" $wangwu
    T 'E2 王五不能查看李四试卷的卷面（含答案）' ($r.Code -ne 200) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'GET' "/exam/paper/$x1" $admin
    T 'E3 管理员可查看任意试卷卷面' ($r.Code -eq 200) "code=$($r.Code)"
    $r = Http 'POST' '/exam/answer/auto-submit/run' $admin
    T 'E4 管理员可手动触发自动收卷扫描（返回 processed）' ($r.Code -eq 200 -and $null -ne $r.Json.data.processed) "code=$($r.Code) resp=$($r.Text.Substring(0,[Math]::Min(100,$r.Text.Length)))"
    $r = Http 'POST' '/exam/answer/auto-submit/run' $lisi
    T 'E5 教师不能触发自动收卷扫描' ($r.Status -eq 403 -or $r.Code -ne 200) "status=$($r.Status) code=$($r.Code)"
} catch {
    Write-Host ("[FAIL] 脚本异常：" + $_.Exception.Message) -ForegroundColor Red
    $fail++
} finally {
    Cleanup
}

Write-Host ""
if ($fail -eq 0) { Write-Host "==== R3 接口验收：PASS=$pass FAIL=$fail ====" -ForegroundColor Green }
else { Write-Host "==== R3 接口验收：PASS=$pass FAIL=$fail ====" -ForegroundColor Red }
if ($fail -gt 0) { exit 1 }