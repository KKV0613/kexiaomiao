# P0-3 课程域边界 + P0-4 试卷/组卷异常（红灯先行）
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File docs\course-paper-boundary.ps1
$ErrorActionPreference = 'Stop'
$gw = 'http://127.0.0.1:8899/api'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$utf8NoBom = New-Object Text.UTF8Encoding $false
$pass = 0; $fail = 0

function T([string]$name, [bool]$ok, [string]$detail = '') {
    if ($ok) {
        Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green
        $script:pass++
    } else {
        Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red
        $script:fail++
    }
}

function Http([string]$method, [string]$path, [string]$token = '', [string]$body = $null) {
    $out = [IO.Path]::GetTempFileName(); $in = $null
    try {
        $a = @('-s', '-o', $out, '-w', '%{http_code}', '-X', $method, "$gw$path")
        if ($token) { $a += @('-H', "Authorization: Bearer $token") }
        if ($null -ne $body) {
            $in = [IO.Path]::GetTempFileName()
            [IO.File]::WriteAllText($in, $body, $utf8NoBom)
            $a += @('-H', 'Content-Type: application/json', '--data-binary', "@$in")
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

function Sql([string]$db, [string]$sql) {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { return (& $mysql -uroot -p12345 -D $db --default-character-set=utf8mb4 -N -B -e $sql 2>$null) }
    finally { $ErrorActionPreference = $old }
}

function Cleanup {
    Sql 'kxm_course' "DELETE FROM exam_course WHERE course_name LIKE '边界课程-%' OR course_name LIKE '边界压测课程-%'" | Out-Null
    Sql 'kxm_exam' "DELETE r FROM exam_examination_record r JOIN exam_examination e ON r.examination_id = e.id WHERE e.examination_name LIKE '边界卷-%' OR e.examination_name LIKE '边界压测卷-%'" | Out-Null
    Sql 'kxm_exam' "DELETE FROM exam_examination_subject WHERE examination_id IN (SELECT id FROM exam_examination WHERE examination_name LIKE '边界卷-%' OR examination_name LIKE '边界压测卷-%')" | Out-Null
    Sql 'kxm_exam' "DELETE FROM exam_examination WHERE examination_name LIKE '边界卷-%' OR examination_name LIKE '边界压测卷-%'" | Out-Null
}

function J($obj) { return ($obj | ConvertTo-Json -Compress -Depth 8) }

$admin = LoginToken 'admin' 'admin123'
$teacher = LoginToken 'teacher' 'teacher123'
$student = LoginToken 'student' 'student123'
if (-not $admin -or -not $teacher -or -not $student) { Write-Host '前置失败：登录不通' -ForegroundColor Red; exit 2 }

Cleanup

try {
    # =================================================================
    Write-Host "`n=== A. 课程域边界（P0-3）===" -ForegroundColor Cyan
    $r = Http 'GET' '/course/999999' $admin
    T 'A1 GET /course/999999 => 业务错误 课程不存在' ($r.Code -eq 1000 -and $r.Msg -match '课程不存在') "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'GET' '/course/0' $admin
    T 'A2 GET /course/0 => 业务错误 课程不存在' ($r.Code -eq 1000 -and $r.Msg -match '课程不存在') "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'GET' '/course/-1' $admin
    T 'A3 GET /course/-1 => 业务错误 课程不存在' ($r.Code -eq 1000 -and $r.Msg -match '课程不存在') "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'GET' '/course/abc' $admin
    T 'A4 GET /course/abc => 400 参数类型错' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'GET' '/course/1' $student
    T 'A5 GET /course/1 学生可看详情' ($r.Code -eq 200 -and $r.Json.data.id -eq 1 -and $r.Json.data.courseName) "code=$($r.Code)"
    $r = Http 'GET' '/course/1/chapters' $student
    $isArr = ($r.Code -eq 200 -and $null -ne $r.Json.data -and @($r.Json.data).Count -ge 0)
    T 'A6 GET /course/1/chapters => 200 数组' $isArr "code=$($r.Code) count=$(@($r.Json.data).Count)"
    $r = Http 'GET' '/course/999999/chapters' $student
    T 'A7 GET /course/999999/chapters => 200 空数组（不 500）' ($r.Code -eq 200 -and @($r.Json.data).Count -eq 0) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'GET' '/course/abc/chapters' $student
    T 'A8 GET /course/abc/chapters => 400' ($r.Code -eq 400) "code=$($r.Code)"

    $r = Http 'POST' '/course' $admin '{}'
    T 'A9 POST /course {} => 400 课程名称不能为空' ($r.Code -eq 400 -and $r.Msg -match '课程名称') "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/course' $admin (J @{ courseName = '   ' })
    T 'A10 POST /course 空白名称 => 400' ($r.Code -eq 400 -and $r.Msg -match '课程名称') "code=$($r.Code) msg=$($r.Msg)"

    $long129 = '边界课程-' + ('长' * 124)
    $r = Http 'POST' '/course' $admin (J @{ courseName = $long129 })
    T 'A11 POST /course 名称 129 字 => 400（不 500）' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"

    $long128 = '边界课程-' + ('长' * 123)
    $r = Http 'POST' '/course' $admin (J @{ courseName = $long128 })
    $edgeId = if ($r.Json -and $r.Json.data) { $r.Json.data } else { 0 }
    T 'A12 POST /course 名称恰 128 字 => 200 建成功' ($r.Code -eq 200 -and $edgeId -gt 0) "code=$($r.Code) id=$edgeId msg=$($r.Msg)"
    if ($edgeId -gt 0) {
        $r2 = Http 'GET' "/course/$edgeId" $admin
        T 'A12b 读回 128 字课程名称完整' ($r2.Code -eq 200 -and $r2.Json.data.courseName.Length -eq 128) "len=$($r2.Json.data.courseName.Length)"
    } else { T 'A12b 读回 128 字课程名称完整' $false '未创建成功' }

    $r = Http 'POST' '/course' $admin (J @{ courseName = '边界课程-level6'; level = 6 })
    T 'A13 POST /course level=6 => 400（1~5）' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/course' $admin (J @{ courseName = '边界课程-level0'; level = 0 })
    T 'A14 POST /course level=0 => 400（1~5）' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/course' $admin (J @{ courseName = '边界课程-状态2'; courseStatus = 2 })
    T 'A15 POST /course courseStatus=2 => 400（0/1）' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/course' $admin $null
    T 'A16 POST /course 无请求体 => 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"

    $full = @{ courseName = '边界课程-教师建课'; college = '信息学院'; major = '软件工程'; teacher = '张老师';
        courseDescription = '课程描述'; cateName = '专业课'; tags = 'Java,Spring'; level = 2; courseStatus = 0 }
    $r = Http 'POST' '/course' $teacher (J $full)
    $cid = if ($r.Json -and $r.Json.data) { $r.Json.data } else { 0 }
    T 'A17 teacher 建课（字段齐全）=> 200' ($r.Code -eq 200 -and $cid -gt 0) "code=$($r.Code) id=$cid msg=$($r.Msg)"
    if ($cid -gt 0) {
        $r2 = Http 'GET' "/course/$cid" $student
        $ok = ($r2.Code -eq 200 -and $r2.Json.data.courseName -eq '边界课程-教师建课' -and $r2.Json.data.creator -eq 'teacher' -and $r2.Json.data.level -eq 2 -and $r2.Json.data.cateName -eq '专业课' -and $r2.Json.data.tags -eq 'Java,Spring')
        T 'A17b 读回课程字段与创建一致' $ok "code=$($r2.Code) creator=$($r2.Json.data.creator) level=$($r2.Json.data.level)"
    } else { T 'A17b 读回课程字段与创建一致' $false '未创建成功' }

    $r = Http 'GET' '/course/page?pageNum=0&pageSize=5' $student
    $ok = ($r.Code -eq 200 -and $r.Json.data.pageNum -eq 1 -and $r.Json.data.pageSize -ge 1 -and $r.Json.data.pageSize -le 100 -and @($r.Json.data.list).Count -le 5)
    T 'A18 page pageNum=0 => 钳到第 1 页' $ok "pageNum=$($r.Json.data.pageNum) pageSize=$($r.Json.data.pageSize)"
    $r = Http 'GET' '/course/page?pageNum=-3&pageSize=5' $student
    $ok = ($r.Code -eq 200 -and $r.Json.data.pageNum -eq 1 -and @($r.Json.data.list).Count -le 5)
    T 'A19 page pageNum=-3 => 钳到第 1 页' $ok "pageNum=$($r.Json.data.pageNum)"
    $r = Http 'GET' '/course/page?pageNum=1&pageSize=0' $student
    $ok = ($r.Code -eq 200 -and $r.Json.data.pageSize -eq 10 -and @($r.Json.data.list).Count -le 10)
    T 'A20 page pageSize=0 => 用默认 10' $ok "pageSize=$($r.Json.data.pageSize) count=$(@($r.Json.data.list).Count)"
    $r = Http 'GET' '/course/page?pageNum=1&pageSize=-5' $student
    $ok = ($r.Code -eq 200 -and $r.Json.data.pageSize -eq 10 -and @($r.Json.data.list).Count -le 10)
    T 'A21 page pageSize=-5 => 用默认 10（不得取消分页返回全表）' $ok "pageSize=$($r.Json.data.pageSize) count=$(@($r.Json.data.list).Count)"

    Sql 'kxm_course' "INSERT INTO exam_course (course_name,creator,operator,tenant_code,level,sort,course_status,access_type,charge_type) WITH RECURSIVE seq AS (SELECT 1 n UNION ALL SELECT n+1 FROM seq WHERE n<120) SELECT CONCAT('边界压测课程-',n),'test','test','gitee',3,100,0,0,0 FROM seq" | Out-Null
    $r = Http 'GET' '/course/page?pageNum=1&pageSize=999999' $student
    $ok = ($r.Code -eq 200 -and $r.Json.data.pageSize -eq 100 -and @($r.Json.data.list).Count -eq 100)
    T 'A22 page pageSize=999999 => 封顶 100 条（Nacos pageSizeMax）' $ok "pageSize=$($r.Json.data.pageSize) count=$(@($r.Json.data.list).Count) total=$($r.Json.data.total)"
    Sql 'kxm_course' "DELETE FROM exam_course WHERE course_name LIKE '边界压测课程-%'" | Out-Null

    $kw = 'x' * 1000
    $r = Http 'GET' "/course/page?pageNum=1&pageSize=10&courseName=$kw" $student
    T 'A23 keyword 1000 字 => 200（不 500）' ($r.Code -eq 200) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'GET' '/course/page?pageNum=1&pageSize=10&courseName=%25' $student
    T 'A24 keyword=% => 200（不 500）' ($r.Code -eq 200) "code=$($r.Code)"

    # =================================================================
    Write-Host "`n=== B. 试卷/组卷边界（P0-4）===" -ForegroundColor Cyan
    $r = Http 'GET' '/exam/paper/999999' $teacher
    T 'B1 GET /exam/paper/999999 => 1000 试卷不存在' ($r.Code -eq 1000 -and $r.Msg -match '试卷不存在') "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'GET' '/exam/paper/abc' $teacher
    T 'B2 GET /exam/paper/abc => 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'GET' '/exam/paper/0' $teacher
    T 'B3 GET /exam/paper/0 => 1000 试卷不存在' ($r.Code -eq 1000) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper/abc/publish' $teacher
    T 'B4 POST /exam/paper/abc/publish => 400' ($r.Code -eq 400) "code=$($r.Code)"
    $r = Http 'DELETE' '/exam/paper/abc' $teacher
    T 'B5 DELETE /exam/paper/abc => 400' ($r.Code -eq 400) "code=$($r.Code)"

    $r = Http 'POST' '/exam/paper' $teacher '{}'
    T 'B6 POST /exam/paper {} => 400/1000 业务或校验失败（非 5xx）' ($r.Code -eq 400 -or $r.Code -eq 1000) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper' $teacher $null
    T 'B7 POST /exam/paper 无请求体 => 400' ($r.Code -eq 400) "code=$($r.Code)"

    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-空卷'; status = 1; subjects = @() })
    T 'B8 空卷（subjects=[]）=> 1000 至少要有一道题' ($r.Code -eq 1000 -and $r.Msg -match '至少') "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-rc0'; randomCount = 0 })
    T 'B9 randomCount=0 => 1000 至少要有一道题' ($r.Code -eq 1000) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-rc负'; randomCount = -5 })
    T 'B10 randomCount=-5 => 1000（不 500/不建卷）' ($r.Code -eq 1000) "code=$($r.Code) msg=$($r.Msg)"

    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-rc999'; randomCount = 999 })
    T 'B11 randomCount=999（题库单选不足）=> 1000 明确提示 数量不足' ($r.Code -eq 1000 -and $r.Msg -match '不足') "code=$($r.Code) msg=$($r.Msg)"

    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-时长0'; durationMinute = 0; randomCount = 1 })
    T 'B12 durationMinute=0 => 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-时长负'; durationMinute = -10; randomCount = 1 })
    T 'B13 durationMinute=-10 => 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-时长超'; durationMinute = 1441; randomCount = 1 })
    T 'B14 durationMinute=1441 => 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-次数负'; maxExamCnt = -1; randomCount = 1 })
    T 'B15 maxExamCnt=-1 => 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-类型5'; type = 5; randomCount = 1 })
    T 'B16 type=5 => 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-状态9'; status = 9; randomCount = 1 })
    T 'B17 status=9 => 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = ('边界卷-' + ('名' * 252)); randomCount = 1 })
    T 'B18 examinationName 256 字 => 400（不 500）' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-时间倒挂'; status = 0; startTime = '2026-12-20T10:00:00'; endTime = '2026-12-19T10:00:00'; randomCount = 1 })
    T 'B19 startTime 晚于 endTime => 1000/400 提示时间' (($r.Code -eq 1000 -or $r.Code -eq 400) -and $r.Msg -match '时间') "code=$($r.Code) msg=$($r.Msg)"

    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-题不存在'; subjects = @(@{ type = 0; id = 999999 }) })
    T 'B20 引用不存在题目 => 1000 题目不存在' ($r.Code -eq 1000 -and $r.Msg -match '题目不存在') "code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-题型9'; subjects = @(@{ type = 9; id = 1 }) })
    T 'B21 不存在题型 type=9 => 1000/400（非 5xx）' (($r.Code -eq 1000 -or $r.Code -eq 400) -and $r.Status -eq 200) "code=$($r.Code) msg=$($r.Msg)"

    # 取一道真实单选题作为样本
    $rq = Http 'GET' '/exam/subject/page?type=0&pageNum=1&pageSize=1' $teacher
    $qid = [long]$rq.Json.data.list[0].id
    $qscore = [int]$rq.Json.data.list[0].score
    T 'B22 前置：取到单选题样本' ($qid -gt 0) "qid=$qid score=$qscore"

    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-正常草稿'; status = 0; durationMinute = 30; subjects = @(@{ type = 0; id = $qid }) })
    $paperId = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    $rd = Http 'GET' "/exam/paper/$paperId" $teacher
    T 'B22b 正常建卷 => 卷面 1 题、总分=题目分' ($r.Code -eq 200 -and $paperId -gt 0 -and $rd.Code -eq 200 -and $rd.Json.data.questionCount -eq 1 -and $rd.Json.data.totalScore -eq $qscore) "pid=$paperId qc=$($rd.Json.data.questionCount) total=$($rd.Json.data.totalScore)"

    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-重复题'; status = 0; durationMinute = 30; subjects = @(@{ type = 0; id = $qid }, @{ type = 0; id = $qid }) })
    $dupPid = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    $rd2 = Http 'GET' "/exam/paper/$dupPid" $teacher
    T 'B23 同一题重复提交两次 => 去重后 1 题、总分不加倍' ($r.Code -eq 200 -and $rd2.Json.data.questionCount -eq 1 -and $rd2.Json.data.totalScore -eq $qscore) "pid=$dupPid qc=$($rd2.Json.data.questionCount) total=$($rd2.Json.data.totalScore)"

    $r1 = Http 'POST' "/exam/paper/$paperId/publish" $teacher
    $rd = Http 'GET' "/exam/paper/$paperId" $teacher
    $s1 = $rd.Json.data.status
    $r2 = Http 'POST' "/exam/paper/$paperId/publish" $teacher
    $rd = Http 'GET' "/exam/paper/$paperId" $teacher
    T 'B24 publish 幂等：连发两次都 200，状态仍为已发布(1)' ($r1.Code -eq 200 -and $r2.Code -eq 200 -and $s1 -eq 1 -and $rd.Json.data.status -eq 1) "s1=$s1 s2=$($rd.Json.data.status)"

    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-直接发布'; status = 1; durationMinute = 30; subjects = @(@{ type = 0; id = $qid }) })
    $pubPid = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    $rd = Http 'GET' "/exam/paper/$pubPid" $teacher
    T 'B25 创建时 status=1 直接发布生效' ($r.Code -eq 200 -and $rd.Json.data.status -eq 1) "pid=$pubPid status=$($rd.Json.data.status)"
    $r = Http 'DELETE' "/exam/paper/$pubPid" $teacher
    $rd = Http 'GET' "/exam/paper/$pubPid" $teacher
    T 'B27 删除已发布但无作答记录的卷 => 200，随后查不到' ($r.Code -eq 200 -and $rd.Code -eq 1000) "code=$($r.Code) after=$($rd.Code)"

    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-待删草稿'; status = 0; durationMinute = 30; subjects = @(@{ type = 0; id = $qid }) })
    $delPid = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    $r = Http 'DELETE' "/exam/paper/$delPid" $teacher
    $rd = Http 'GET' "/exam/paper/$delPid" $teacher
    T 'B26a 删除草稿卷（无作答记录）=> 200' ($r.Code -eq 200 -and $rd.Code -eq 1000) "code=$($r.Code) after=$($rd.Code)"
    $r = Http 'DELETE' "/exam/paper/$delPid" $teacher
    T 'B26b 重复删除同一卷 => 1000 试卷不存在' ($r.Code -eq 1000) "code=$($r.Code) msg=$($r.Msg)"

    # 有作答记录的卷不许删
    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-有作答'; status = 1; durationMinute = 30; maxExamCnt = 0; subjects = @(@{ type = 0; id = $qid }) })
    $recPid = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    $rs = Http 'POST' "/exam/answer/start/$recPid" $student
    $rid = if ($rs.Json -and $rs.Json.data) { [long]$rs.Json.data.recordId } else { 0 }
    $rsub = Http 'POST' "/exam/answer/submit/$rid" $student
    T 'B28 前置：学生开考并交卷生成作答记录' ($rs.Code -eq 200 -and $rid -gt 0 -and $rsub.Code -eq 200) "pid=$recPid rid=$rid start=$($rs.Code) submit=$($rsub.Code)"
    $r = Http 'DELETE' "/exam/paper/$recPid" $teacher
    T 'B28b 删除已有作答记录的试卷 => 1000 拒绝' ($r.Code -eq 1000 -and $r.Msg -match '作答') "code=$($r.Code) msg=$($r.Msg)"
    $rd = Http 'GET' "/exam/paper/$recPid" $admin
    T 'B28c 被拒后试卷仍然存在' ($rd.Code -eq 200) "code=$($rd.Code)"

    $r = Http 'GET' '/exam/paper/page?pageNum=1&pageSize=-1' $teacher
    $ok = ($r.Code -eq 200 -and $r.Json.data.pageSize -eq 10 -and @($r.Json.data.list).Count -le 10)
    T 'B29 paper/page pageSize=-1 => 用默认 10' $ok "pageSize=$($r.Json.data.pageSize) count=$(@($r.Json.data.list).Count)"
    $r = Http 'GET' '/exam/paper/page?pageNum=0&pageSize=5' $teacher
    T 'B30 paper/page pageNum=0 => 钳到第 1 页' ($r.Code -eq 200 -and $r.Json.data.pageNum -eq 1) "pageNum=$($r.Json.data.pageNum)"
    $r = Http 'GET' '/exam/paper/page?pageNum=1&pageSize=0' $teacher
    T 'B30b paper/page pageSize=0 => 默认 10' ($r.Code -eq 200 -and $r.Json.data.pageSize -eq 10) "pageSize=$($r.Json.data.pageSize)"

    Sql 'kxm_exam' "INSERT INTO exam_examination (examination_name,type,total_score,status,creator,operator,tenant_code,sort,access_type,max_exam_cnt,show_subject_type,exam_duration_minute) WITH RECURSIVE seq AS (SELECT 1 n UNION ALL SELECT n+1 FROM seq WHERE n<120) SELECT CONCAT('边界压测卷-',n),0,5,0,'test','test','gitee',0,0,1,1,30 FROM seq" | Out-Null
    $r = Http 'GET' '/exam/paper/page?pageNum=1&pageSize=999999' $teacher
    $ok = ($r.Code -eq 200 -and $r.Json.data.pageSize -eq 100 -and @($r.Json.data.list).Count -eq 100)
    T 'B31 paper/page pageSize=999999 => 封顶 100 条' $ok "pageSize=$($r.Json.data.pageSize) count=$(@($r.Json.data.list).Count) total=$($r.Json.data.total)"
    Sql 'kxm_exam' "DELETE FROM exam_examination WHERE examination_name LIKE '边界压测卷-%'" | Out-Null

    $r = Http 'GET' '/exam/paper/page?pageNum=1&pageSize=10&status=99' $teacher
    T 'B32 paper/page status=99 => 200 空列表' ($r.Code -eq 200 -and $r.Json.data.total -eq 0 -and @($r.Json.data.list).Count -eq 0) "total=$($r.Json.data.total)"
    $r = Http 'GET' '/exam/paper/page?pageNum=1&pageSize=10&status=abc' $teacher
    T 'B33 paper/page status=abc => 400' ($r.Code -eq 400) "code=$($r.Code)"
    $r = Http 'GET' '/exam/paper/page?pageNum=99999&pageSize=10' $teacher
    T 'B34 paper/page 第 99999 页 => 200 空列表、total>0' ($r.Code -eq 200 -and @($r.Json.data.list).Count -eq 0 -and $r.Json.data.total -gt 0) "total=$($r.Json.data.total)"

    $r = Http 'POST' '/exam/paper' $teacher (J @{ examinationName = '边界卷-随机5题'; status = 0; durationMinute = 30; randomCount = 5 })
    $rp = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    $rd = Http 'GET' "/exam/paper/$rp" $teacher
    T 'B35 randomCount=5（恰好等于题库单选存量）=> 200 且 5 题' ($r.Code -eq 200 -and $rd.Json.data.questionCount -eq 5) "pid=$rp qc=$($rd.Json.data.questionCount)"
} finally {
    Cleanup
}

Write-Host "`n==================================================" -ForegroundColor Cyan
Write-Host ("P0-3/P0-4 结果: PASS={0} FAIL={1}" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { exit 1 } else { exit 0 }