# A1 验收（接口层）：F8 课程建设 —— 建课 / 编辑 / 章节编排 / 上架下架 / 公开浏览 / 越权
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File docs\A1-check.ps1
$ErrorActionPreference = 'Stop'
$gw = 'http://127.0.0.1:8899/api'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$utf8NoBom = New-Object Text.UTF8Encoding $false
$pass = 0; $fail = 0
$runTag = Get-Date -Format 'HHmmss'
$cname = "A1-验收课程-$runTag"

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

function Sql([string]$sql, [string]$db = 'kxm_course') {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { return (& $mysql -uroot -p12345 -D $db --default-character-set=utf8mb4 -N -B -e $sql 2>$null) }
    finally { $ErrorActionPreference = $old }
}

function Cleanup {
    $ids = Sql "SELECT id FROM exam_course WHERE course_name LIKE 'A1-%'" | Where-Object { $_ }
    foreach ($i in $ids) {
        Sql "DELETE FROM exam_course_chapter WHERE course_id=$i; DELETE FROM exam_course WHERE id=$i" | Out-Null
    }
}

function PageHas([string]$token, [string]$name) {
    $q = '/course/page?pageNum=1&pageSize=100&courseName=' + [uri]::EscapeDataString($name)
    $r = Http 'GET' $q $token
    $hit = $false
    if ($r.Json -and $r.Json.data -and $r.Json.data.list) {
        $hit = @($r.Json.data.list | Where-Object { $_.courseName -eq $name }).Count -gt 0
    }
    return @{ Hit = $hit; Code = $r.Code; Total = if ($r.Json -and $r.Json.data) { $r.Json.data.total } else { -1 } }
}

$admin = LoginToken 'admin' 'admin123'
$teacher = LoginToken 'teacher' 'teacher123'
$student = LoginToken 'student' 'student123'
T '三角色登录' ([bool]$admin -and [bool]$teacher -and [bool]$student)

Cleanup

try {
    Write-Host "`n=== 1. 新建课程：默认未上架、归属当前教师、未登录/学生不可见 ===" -ForegroundColor Cyan
    $body = J @{ courseName = $cname; college = '计算机学院'; major = '软件工程'; teacher = '张老师';
                 cateName = '计算机'; tags = 'Java,Spring'; level = 2; courseDescription = 'A1 验收用课程' }
    $r = Http 'POST' '/course' $teacher $body
    $cid = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    T '1 teacher 新建课程 → 200 返回 id' ($r.Code -eq 200 -and $cid -gt 0) ("code={0} id={1} msg={2}" -f $r.Code, $cid, $r.Msg)

    $r = Http 'GET' "/course/$cid" $teacher
    $c = $r.Json.data
    $ok = ($r.Code -eq 200 -and $c.creator -eq 'teacher' -and [long]$c.ownerId -eq 4 -and $c.courseStatus -eq 1 -and $c.cateName -eq '计算机' -and $c.tags -eq 'Java,Spring' -and $c.level -eq 2)
    T '2 详情：creator=teacher、ownerId=4、默认 courseStatus=1（未上架）' $ok ("code={0} creator={1} ownerId={2} status={3}" -f $r.Code, $c.creator, $c.ownerId, $c.courseStatus)

    $r = Http 'GET' "/course/$cid" $student
    T '3 student 看未上架课程详情 → 403' ($r.Code -eq 403) ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'GET' "/course/$cid" ''
    T '4 未登录看未上架课程详情 → 403（不是 401，说明公开白名单生效但被可见性拦截）' ($r.Code -eq 403) ("http={0} code={1} msg={2}" -f $r.Status, $r.Code, $r.Msg)

    $p = PageHas $student $cname
    T '5 student 课程广场看不到未上架课程' ($p.Code -eq 200 -and -not $p.Hit) ("code={0} hit={1}" -f $p.Code, $p.Hit)

    $r = Http 'GET' '/course/page?pageNum=1&pageSize=100' ''
    $names = @()
    if ($r.Json -and $r.Json.data -and $r.Json.data.list) { $names = @($r.Json.data.list | ForEach-Object { [string]$_.courseName }) }
    $hasDemo = @($names | Where-Object { $_ -eq '示例课程' }).Count -gt 0
    $hasNew = @($names | Where-Object { $_ -eq $cname }).Count -gt 0
    T '6 未登录可浏览课程广场（200）且只含已上架课程（含示例课程、不含新课程）' ($r.Code -eq 200 -and $hasDemo -and -not $hasNew) ("code={0} demo={1} new={2} total={3}" -f $r.Code, $hasDemo, $hasNew, $r.Json.data.total)

    $r = Http 'GET' "/course/page?pageNum=1&pageSize=100&courseName=$([uri]::EscapeDataString($cname))&mine=true" $teacher
    $hitMine = ($r.Code -eq 200 -and $r.Json.data.list -and @($r.Json.data.list | Where-Object { $_.id -eq $cid }).Count -eq 1)
    T '7 teacher mine=true 能看到自己的未上架课程' $hitMine ("code={0} total={1}" -f $r.Code, $r.Json.data.total)

    $r = Http 'GET' "/course/page?pageNum=1&pageSize=100&courseName=$([uri]::EscapeDataString($cname))&mine=true" $student
    $hitStu = ($r.Code -eq 200 -and @($r.Json.data.list | Where-Object { $_.id -eq $cid }).Count -eq 0)
    T '8 student mine=true 仍看不到未上架课程' $hitStu ("code={0}" -f $r.Code)

    Write-Host "`n=== 2. 编辑课程：归属教师/管理员可改，其余 403，参数非法 400 ===" -ForegroundColor Cyan
    $upd = J @{ courseName = "$cname-改"; college = '信息学院'; cateName = '软件工程'; tags = 'Java,微服务'; level = 4; courseDescription = '改后的简介' }
    $r = Http 'PUT' "/course/$cid" $teacher $upd
    T '9 teacher 编辑自己的课程 → 200' ($r.Code -eq 200) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'GET' "/course/$cid" $teacher
    $c = $r.Json.data
    $ok = ($r.Code -eq 200 -and $c.courseName -eq "$cname-改" -and $c.college -eq '信息学院' -and $c.cateName -eq '软件工程' -and $c.tags -eq 'Java,微服务' -and $c.level -eq 4 -and $c.courseDescription -eq '改后的简介')
    T '10 读回字段已更新（名称/学院/分类/标签/难度/简介）' $ok ("name={0} cate={1} level={2}" -f $c.courseName, $c.cateName, $c.level)

    $r = Http 'PUT' "/course/$cid" $student $upd
    T '11 student 编辑课程 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)
    $r = Http 'PUT' '/course/1' $teacher $upd
    T '12 teacher 改他人课程（示例课程 creator=admin）→ 403' ($r.Code -eq 403) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'PUT' "/course/$cid" $admin (J @{ courseName = "$cname-改"; simpleDesc = '管理员改为大纲要点' })
    T '13 admin 可编辑任意课程 → 200' ($r.Code -eq 200) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'PUT' '/course/999999' $teacher $upd
    T '14 编辑不存在的课程 → 1000 课程不存在' ($r.Code -eq 1000 -and $r.Msg -match '课程不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'PUT' "/course/$cid" $teacher (J @{ courseName = '   ' })
    T '15 编辑空白名称 → 400' ($r.Code -eq 400) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'PUT' "/course/$cid" $teacher (J @{ courseName = "$cname-改"; level = 9 })
    T '16 编辑 level=9 → 400' ($r.Code -eq 400) ("code={0}" -f $r.Code)
    $r = Http 'PUT' "/course/$cid" ''
    T '17 未登录调用编辑 → 401（写接口不公开）' ($r.Status -eq 401) ("http={0}" -f $r.Status)

    Write-Host "`n=== 3. 章节编排：增 / 改 / 删 / 越权 / 边界 ===" -ForegroundColor Cyan
    $r = Http 'POST' "/course/$cid/chapters" $teacher (J @{ title = '第一章 绪论'; chapterDesc = '掌握课程基本概念'; level = 1 })
    $ch1 = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    T '18 teacher 新增第一章 → 200' ($r.Code -eq 200 -and $ch1 -gt 0) ("code={0} id={1} msg={2}" -f $r.Code, $ch1, $r.Msg)
    $r = Http 'POST' "/course/$cid/chapters" $teacher (J @{ title = '第二章 核心原理'; chapterDesc = '能独立推导核心流程'; level = 2 })
    $ch2 = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    T '19 teacher 新增第二章 → 200' ($r.Code -eq 200 -and $ch2 -gt 0) ("code={0} id={1}" -f $r.Code, $ch2)

    $r = Http 'GET' "/course/$cid/chapters" $teacher
    $chs = @($r.Json.data)
    $ok = ($r.Code -eq 200 -and $chs.Count -eq 2 -and $chs[0].title -eq '第一章 绪论' -and $chs[0].sort -eq 1 -and $chs[0].level -eq 1 -and $chs[0].chapterDesc -eq '掌握课程基本概念' -and $chs[1].title -eq '第二章 核心原理' -and $chs[1].sort -eq 2 -and $chs[1].level -eq 2)
    T '20 章节列表：2 条按 sort 升序，含学习目标与难度标签' $ok ("count={0} t0={1} sort0={2} level0={3} desc0={4}" -f $chs.Count, $chs[0].title, $chs[0].sort, $chs[0].level, $chs[0].chapterDesc)

    $r = Http 'GET' "/course/$cid/chapters" $student
    T '21 student 看未上架课程的章节 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)
    $r = Http 'GET' "/course/$cid/chapters" ''
    T '22 未登录看未上架课程的章节 → 403' ($r.Code -eq 403) ("http={0} code={1}" -f $r.Status, $r.Code)
    $r = Http 'POST' "/course/$cid/chapters" $student (J @{ title = '学生乱加章节' })
    T '23 student 新增章节 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)
    $r = Http 'POST' '/course/1/chapters' $teacher (J @{ title = '改别人课程的章节' })
    T '24 teacher 给他人课程加章节 → 403' ($r.Code -eq 403) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'POST' "/course/$cid/chapters" $teacher (J @{ title = '   ' })
    T '25 章节标题空白 → 400' ($r.Code -eq 400) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'POST' "/course/$cid/chapters" $teacher (J @{ title = '难度越界章节'; level = 9 })
    T '26 章节 level=9（1~3）→ 400' ($r.Code -eq 400) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'POST' '/course/999999/chapters' $teacher (J @{ title = '孤儿章节' })
    T '27 给不存在的课程加章节 → 1000 课程不存在' ($r.Code -eq 1000 -and $r.Msg -match '课程不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)

    $r = Http 'PUT' "/course/$cid/chapters/$ch1" $teacher (J @{ title = '第一章 绪论（修订）'; chapterDesc = '修订后的学习目标'; level = 3 })
    T '28 teacher 编辑章节 → 200' ($r.Code -eq 200) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'GET' "/course/$cid/chapters" $teacher
    $chs = @($r.Json.data)
    $ok = ($r.Code -eq 200 -and $chs.Count -eq 2 -and $chs[0].title -eq '第一章 绪论（修订）' -and $chs[0].level -eq 3 -and $chs[0].chapterDesc -eq '修订后的学习目标' -and $chs[0].sort -eq 1)
    T '29 章节编辑生效且 sort 保持不变' $ok ("t0={0} level0={1} sort0={2}" -f $chs[0].title, $chs[0].level, $chs[0].sort)

    $r = Http 'POST' '/course' $teacher (J @{ courseName = "$cname-另一门"; level = 2 })
    $cid2 = if ($r.Json -and $r.Json.data) { [long]$r.Json.data } else { 0 }
    $r = Http 'PUT' "/course/$cid2/chapters/$ch1" $teacher (J @{ title = '串课改章节' })
    T '30 用自己另一门课的 courseId 改本章节 → 1000 章节不存在' ($cid2 -gt 0 -and $r.Code -eq 1000 -and $r.Msg -match '章节不存在') ("cid2={0} code={1} msg={2}" -f $cid2, $r.Code, $r.Msg)
    $r = Http 'DELETE' "/course/$cid2/chapters/$ch1" $teacher
    T '30b 用自己另一门课的 courseId 删本章节 → 1000 章节不存在' ($r.Code -eq 1000 -and $r.Msg -match '章节不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)
    # 收尾：另一门课软删（软删后本章节仍挂在原课程 $cid 上，不影响后续断言）
    $null = Http 'DELETE' "/course/$cid2" $teacher
    $r = Http 'PUT' "/course/$cid/chapters/$ch1" $student (J @{ title = '学生改章节' })
    T '31 student 编辑章节 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)
    $r = Http 'DELETE' "/course/$cid/chapters/$ch1" $student
    T '32 student 删除章节 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)
    $r = Http 'DELETE' "/course/$cid/chapters/$ch2" $teacher
    T '33 teacher 删除第二章 → 200' ($r.Code -eq 200) ("code={0}" -f $r.Code)
    $r = Http 'DELETE' "/course/$cid/chapters/$ch2" $teacher
    T '34 重复删除同一章节 → 1000 章节不存在' ($r.Code -eq 1000) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'GET' "/course/$cid/chapters" $teacher
    T '35 删除后章节只剩 1 条' ($r.Code -eq 200 -and @($r.Json.data).Count -eq 1) ("count={0}" -f @($r.Json.data).Count)

    Write-Host "`n=== 4. 上架 / 下架：上架后学生与未登录可见，下架后立刻隐藏 ===" -ForegroundColor Cyan
    $r = Http 'POST' "/course/$cid/publish" $student
    T '36 student 上架课程 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)
    $r = Http 'POST' '/course/1/publish' $teacher
    T '37 teacher 上架他人课程 → 403' ($r.Code -eq 403) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'POST' "/course/$cid/publish" $teacher
    T '38 teacher 上架自己的课程 → 200' ($r.Code -eq 200) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'GET' "/course/$cid" $teacher
    T '39 上架后 courseStatus=0' ($r.Code -eq 200 -and $r.Json.data.courseStatus -eq 0) ("status={0}" -f $r.Json.data.courseStatus)

    $r = Http 'GET' "/course/$cid" $student
    T '40 student 可看已上架课程详情 → 200' ($r.Code -eq 200 -and $r.Json.data.id -eq $cid) ("code={0}" -f $r.Code)
    $r = Http 'GET' "/course/$cid" ''
    T '41 未登录可看已上架课程详情 → 200' ($r.Code -eq 200) ("http={0} code={1}" -f $r.Status, $r.Code)
    $r = Http 'GET' "/course/$cid/chapters" ''
    T '42 未登录可看已上架课程章节 → 200 且 1 条' ($r.Code -eq 200 -and @($r.Json.data).Count -eq 1) ("code={0} count={1}" -f $r.Code, @($r.Json.data).Count)
    $p = PageHas $student ($cname + '-改')
    T '43 student 课程广场出现已上架课程' ($p.Code -eq 200 -and $p.Hit) ("code={0} hit={1}" -f $p.Code, $p.Hit)
    $r = Http 'POST' "/course/$cid/publish" $teacher
    T '44 重复上架幂等 → 200' ($r.Code -eq 200) ("code={0}" -f $r.Code)

    $r = Http 'POST' "/course/$cid/unpublish" $teacher
    T '45 teacher 下架自己的课程 → 200' ($r.Code -eq 200) ("code={0}" -f $r.Code)
    $r = Http 'GET' "/course/$cid" $student
    $p = PageHas $student ($cname + '-改')
    T '46 下架后 student 详情 403 且列表不含' ($r.Code -eq 403 -and -not $p.Hit) ("detail={0} hit={1}" -f $r.Code, $p.Hit)
    $r = Http 'POST' "/course/$cid/unpublish" $student
    T '47 student 下架课程 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

    Write-Host "`n=== 5. 课程分类标签体系 ===" -ForegroundColor Cyan
    $r = Http 'GET' '/course/categories' ''
    $cats = @($r.Json.data)
    T '48 未登录可取课程分类（>=3 个）' ($r.Code -eq 200 -and $cats.Count -ge 3) ("code={0} cats={1}" -f $r.Code, ($cats -join ','))

    Write-Host "`n=== 6. 删除课程（软删） ===" -ForegroundColor Cyan
    $r = Http 'DELETE' "/course/$cid" $student
    T '49 student 删除课程 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)
    $r = Http 'DELETE' "/course/$cid" $teacher
    T '50 teacher 删除自己的课程 → 200' ($r.Code -eq 200) ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $r = Http 'GET' "/course/$cid" $teacher
    T '51 删除后详情 → 1000 课程不存在' ($r.Code -eq 1000 -and $r.Msg -match '课程不存在') ("code={0} msg={1}" -f $r.Code, $r.Msg)
    $p = PageHas $teacher ($cname + '-改')
    T '52 删除后教师列表也不再出现' (-not $p.Hit) ("hit={0}" -f $p.Hit)
    $r = Http 'DELETE' "/course/$cid" $teacher
    T '53 重复删除 → 1000 课程不存在' ($r.Code -eq 1000) ("code={0}" -f $r.Code)

    Write-Host "`n=== 7. 示例课程为已上架（公开浏览基线） ===" -ForegroundColor Cyan
    $r = Http 'GET' '/course/1' $student
    T '54 student 看示例课程详情 200 且 courseStatus=0（已上架）' ($r.Code -eq 200 -and $r.Json.data.courseStatus -eq 0) ("code={0} status={1}" -f $r.Code, $r.Json.data.courseStatus)
} finally {
    Cleanup
}

Write-Host ""
Write-Host ("结果：PASS={0}  FAIL={1}" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { exit 1 }