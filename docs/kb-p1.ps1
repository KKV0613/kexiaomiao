# F4 课件与知识库管理 · 边界验收（红灯先行）
# 覆盖：上传校验 15 / 任务状态机 10 / 删除下载 9 / 越权 6 / 一致性 4
# 依据：任务书「文件上传 → AI 服务解析清洗切分向量化；Qdrant 版本与增量；任务监控与失败重试」
#       开题「课件上传通过 RocketMQ 异步解耦，由 AI 服务完成向量入库」
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File docs\kb-p1.ps1 [-SkipFault]
param([switch]$SkipFault)
$ErrorActionPreference = 'Stop'

$gw = 'http://127.0.0.1:8899/api'
$ai = 'http://127.0.0.1:8000'
$qdrant = 'http://192.168.100.128:6333'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$fixtures = Join-Path $PSScriptRoot 'fixtures\f4'
$utf8NoBom = New-Object Text.UTF8Encoding $false
$runTag = Get-Date -Format 'HHmmss'
$pass = 0; $fail = 0
$createdCourseIds = @()

function T([string]$name, [bool]$ok, [string]$detail = '') {
    if ($ok) {
        Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green
        $script:pass++
    } else {
        Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red
        $script:fail++
    }
}

function Http([string]$method, [string]$path, [string]$token = '', [string]$body = $null,
              [string]$contentType = 'application/json') {
    $out = [IO.Path]::GetTempFileName(); $in = $null
    try {
        $a = @('-s', '-o', $out, '-w', '%{http_code}', '-X', $method, "$gw$path")
        if ($token) { $a += @('-H', "Authorization: Bearer $token") }
        if ($null -ne $body) {
            $in = [IO.Path]::GetTempFileName()
            [IO.File]::WriteAllText($in, $body, $utf8NoBom)
            $a += @('-H', ("Content-Type: {0}" -f $contentType), '--data-binary', "@$in")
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

# 上传：$fileName 覆盖磁盘文件名（用于路径穿越 / 中文名 / 双扩展名用例）
function Upload([string]$path, [long]$courseId, [string]$token, [string]$fileName = '', [string]$field = 'file') {
    $out = [IO.Path]::GetTempFileName()
    try {
        $a = @('-s', '-o', $out, '-w', '%{http_code}', '-X', 'POST', "$gw/course/material/upload")
        if ($token) { $a += @('-H', "Authorization: Bearer $token") }
        $spec = if ($fileName) { "$path;filename=$fileName" } else { $path }
        $a += @('-F', ("{0}=@{1}" -f $field, $spec))
        $a += @('-F', ("courseId={0}" -f $courseId))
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
    }
}

function ReplaceFile([long]$id, [string]$path, [string]$token) {
    $out = [IO.Path]::GetTempFileName()
    try {
        $a = @('-s', '-o', $out, '-w', '%{http_code}', '-X', 'PUT', "$gw/course/material/$id/file")
        if ($token) { $a += @('-H', "Authorization: Bearer $token") }
        $a += @('-F', ("file=@{0}" -f $path))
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
    }
}

function NacosGet([string]$dataId) {
    # 必须按行合并：curl 输出到 PS 是字符串数组，直接 [string] 会用空格把换行压平 → yaml 结构被破坏
    return ((& curl.exe -s "http://192.168.100.128:8848/nacos/v1/cs/configs?dataId=$dataId&group=DEFAULT_GROUP") -join "`n")
}

function NacosPublish([string]$dataId, [string]$content) {
    $tmp = [IO.Path]::GetTempFileName()
    try {
        [IO.File]::WriteAllText($tmp, $content, $utf8NoBom)
        return [string](& curl.exe -s -X POST 'http://192.168.100.128:8848/nacos/v1/cs/configs' `
            --data-urlencode "dataId=$dataId" --data-urlencode 'group=DEFAULT_GROUP' `
            --data-urlencode 'type=yaml' --data-urlencode "content@$tmp")
    } finally { Remove-Item $tmp -Force -ErrorAction SilentlyContinue }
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

function SqlExec([string]$sql) { $null = Sql $sql }

function NewCourse([string]$name, [string]$creator, [string]$ownerId) {
    $owner = if ($ownerId) { $ownerId } else { 'NULL' }
    $sql = "INSERT INTO kxm_course.exam_course (course_name,college,major,teacher,course_description,creator,create_time,operator,update_time,is_deleted,tenant_code,sort,course_status,access_type,level,owner_id) " +
           "VALUES ('$name','计算机学院','软件工程','张老师','F4 验收临时课程','$creator',NOW(),'$creator',NOW(),0,'',100,0,0,3,$owner); SELECT LAST_INSERT_ID();"
    $id = [long](Sql $sql | Select-Object -First 1)
    $script:createdCourseIds += $id
    return $id
}

function AddMember([long]$courseId, [long]$userId) {
    SqlExec "INSERT INTO kxm_course.exam_course_member (course_id,user_id,creator,create_time,is_deleted,tenant_code) VALUES ($courseId,$userId,'test',NOW(),0,'')"
}

function CleanupCourses() {
    foreach ($cid in $script:createdCourseIds) {
        $docIds = Sql "SELECT doc_id FROM course_material WHERE course_id=$cid"
        foreach ($d in $docIds) {
            if ($d) { $null = & curl.exe -s -X DELETE "$ai/v1/index/$d" }
        }
        SqlExec "DELETE FROM kb_chunk WHERE course_id=$cid; DELETE FROM kb_task WHERE course_id=$cid; DELETE FROM course_material WHERE course_id=$cid; DELETE FROM exam_course_member WHERE course_id=$cid; DELETE FROM exam_course WHERE id=$cid"
    }
}

function MaterialStatus([long]$id, [string]$token) {
    $r = Http 'GET' "/course/material/$id" $token
    if ($r.Json -and $r.Json.data) { return [string]$r.Json.data.status }
    return ''
}

function WaitMaterial([long]$id, [string]$token, [string]$expect, [int]$timeoutSec = 180) {
    $deadline = (Get-Date).AddSeconds($timeoutSec)
    $last = ''
    $emptyStreak = 0
    while ((Get-Date) -lt $deadline) {
        $last = MaterialStatus $id $token
        if ([string]::IsNullOrEmpty($last)) {
            $emptyStreak++
            if ($emptyStreak -ge 3) { return '' }   # 接口不存在 / 一直查不到：快速返回，别把红灯跑成 3 分钟
        } else { $emptyStreak = 0 }
        if ($last -eq $expect) { return $last }
        if ($last -eq 'FAILED' -and $expect -ne 'FAILED') { return $last }
        Start-Sleep -Milliseconds 1500
    }
    return $last
}

function QdrantCount([string]$docId) {
    # 坑（Windows PowerShell 5.1）：`curl --data-binary "<json>"` 里内联的双引号会被参数解析吃掉，
    # Qdrant 收到的是坏 JSON → 400 → 一律返回 -1。脚本用 pwsh 7 跑正常，套件用 5.1 跑就翻车。
    # 因此 JSON 一律先落文件，再用 --data-binary "@file" 提交。
    $body = @{ filter = @{ must = @(@{ key = 'metadata.doc_id'; match = @{ value = $docId } }) }; exact = $true } | ConvertTo-Json -Depth 8 -Compress
    $debugLog = Join-Path $PSScriptRoot 'logs\kb-qdrant-debug.log'
    $bodyFile = [IO.Path]::GetTempFileName()
    [IO.File]::WriteAllText($bodyFile, $body, (New-Object Text.UTF8Encoding $false))
    try {
        for ($i = 0; $i -lt 3; $i++) {
            $out = [IO.Path]::GetTempFileName()
            try {
                $code = & curl.exe -s --noproxy '*' --max-time 20 -o $out -w '%{http_code}' `
                    -X POST "$qdrant/collections/kxm_kb/points/count" `
                    -H 'Content-Type: application/json' --data-binary "@$bodyFile"
                $txt = ''
                if (Test-Path $out) { $txt = [IO.File]::ReadAllText($out, [Text.Encoding]::UTF8) }
                if ($code -eq '200' -and $txt) {
                    try {
                        $obj = $txt | ConvertFrom-Json
                        if ($null -ne $obj.result -and $null -ne $obj.result.count) { return [int]$obj.result.count }
                    } catch { }
                }
                Add-Content -Path $debugLog -Value ("[{0}] doc={1} try={2} http={3} raw={4}" -f (Get-Date -Format 'HH:mm:ss'), $docId, $i, $code, $txt) -Encoding UTF8
            } catch {
                Add-Content -Path $debugLog -Value ("[{0}] doc={1} try={2} err={3}" -f (Get-Date -Format 'HH:mm:ss'), $docId, $i, $_.Exception.Message) -Encoding UTF8
            } finally { Remove-Item $out -Force -ErrorAction SilentlyContinue }
            Start-Sleep -Seconds 2
        }
    } finally { Remove-Item $bodyFile -Force -ErrorAction SilentlyContinue }
    return -1
}
function WaitQdrantCount([string]$docId, [int]$want, [int]$timeoutSec = 30) {
    # 写/删向量是异步落盘，按期望值轮询；一直拿不到确切值才返回 -1
    $deadline = (Get-Date).AddSeconds($timeoutSec)
    $last = -1
    while ((Get-Date) -lt $deadline) {
        $last = QdrantCount $docId
        if ($last -eq $want) { return $last }
        Start-Sleep -Seconds 2
    }
    return $last
}
function ChunkCount([string]$docId) {
    $n = Sql "SELECT COUNT(*) FROM kb_chunk WHERE doc_id='$docId'"
    if ($null -eq $n) { return -1 }
    return [int]($n | Select-Object -First 1)
}

Write-Host "== F4 课件与知识库边界验收（run $runTag）==" -ForegroundColor Cyan
if (-not (Test-Path (Join-Path $fixtures 'sort.pdf'))) { throw "缺少夹具：请先跑 ai\.venv\Scripts\python.exe docs\kb-fixtures.py" }

# ---------- 0. 登录与夹具 ----------
# 清理上一轮残留的验收课程（含子表），保证脚本可重复执行
$stale = Sql "SELECT id FROM exam_course WHERE course_name LIKE 'F4验收-%'"
foreach ($s in $stale) {
    if ($s) {
        SqlExec "DELETE FROM kb_chunk WHERE course_id=$s; DELETE FROM kb_task WHERE course_id=$s; DELETE FROM course_material WHERE course_id=$s; DELETE FROM exam_course_member WHERE course_id=$s; DELETE FROM exam_course WHERE id=$s"
    }
}

$adminTk = LoginToken 'admin' 'admin123'
$teacherTk = LoginToken 'teacher' 'teacher123'
$studentTk = LoginToken 'student' 'student123'
$previewTk = LoginToken 'preview' 'admin123'
if (-not $adminTk -or -not $teacherTk -or -not $studentTk -or -not $previewTk) { throw '登录失败，服务未就绪' }

$courseT = NewCourse "F4验收-教师课程-$runTag" 'teacher' '4'   # 归属 teacher(id=4)，上架
$courseA = NewCourse "F4验收-管理员课程-$runTag" 'admin' 'NULL' # 归属 admin，上架
$courseOff = NewCourse "F4验收-下架课程-$runTag" 'teacher' '4'  # 归属 teacher，下架
SqlExec "UPDATE exam_course SET course_status=1 WHERE id=$courseOff"
AddMember $courseT 5
AddMember $courseOff 5
Write-Host ("夹具课程：T={0} A={1} OFF={2}" -f $courseT, $courseA, $courseOff) -ForegroundColor DarkGray

# ---------- A. 上传校验（15） ----------
$r = Upload (Join-Path $fixtures 'sort.pdf') $courseT ''
T 'A1 未登录上传 → 401' ($r.Status -eq 401 -or $r.Code -eq 401) ("HTTP {0} code={1}" -f $r.Status, $r.Code)

$r = Upload (Join-Path $fixtures 'sort.pdf') $courseT $studentTk
T 'A2 学生上传 → 403' ($r.Code -eq 403) ("HTTP {0} code={1} msg={2}" -f $r.Status, $r.Code, $r.Msg)

$r = Upload (Join-Path $fixtures 'sort.pdf') $courseT $previewTk
T 'A3 preview 上传 → 403' ($r.Code -eq 403) ("HTTP {0} code={1}" -f $r.Status, $r.Code)

$r = Upload (Join-Path $fixtures 'sort.pdf') $courseT $teacherTk '' 'wrongfield'
T 'A4 缺 file 字段 → 400' ($r.Code -eq 400) ("HTTP {0} code={1}" -f $r.Status, $r.Code)

$r = Upload (Join-Path $fixtures 'empty.pdf') $courseT $teacherTk
T 'A5 0 字节文件 → 400' ($r.Code -eq 400) ("HTTP {0} code={1} msg={2}" -f $r.Status, $r.Code, $r.Msg)

$r = Upload (Join-Path $fixtures 'payload.exe') $courseT $teacherTk
T 'A6 .exe → 400' ($r.Code -eq 400) ("HTTP {0} code={1} msg={2}" -f $r.Status, $r.Code, $r.Msg)

$r = Upload (Join-Path $fixtures 'shell.pdf.exe') $courseT $teacherTk
T 'A7 a.pdf.exe 双扩展名 → 400' ($r.Code -eq 400) ("HTTP {0} code={1} msg={2}" -f $r.Status, $r.Code, $r.Msg)

$r = Upload (Join-Path $fixtures 'legacy.doc') $courseT $teacherTk
T 'A8 旧版 .doc → 400 且提示转 docx' ($r.Code -eq 400 -and $r.Msg -match 'docx|pptx') ("code={0} msg={1}" -f $r.Code, $r.Msg)

$r = Upload (Join-Path $fixtures 'big.pdf') $courseT $teacherTk
T 'A9 51MB 超限 → 400' ($r.Code -eq 400) ("HTTP {0} code={1} msg={2}" -f $r.Status, $r.Code, $r.Msg)

$r = Upload (Join-Path $fixtures 'sort.pdf') $courseT $teacherTk '../../evil.pdf'
$nameOk = ($r.Code -eq 200 -and $r.Json.data.fileName -notmatch '\.\.' -and $r.Json.data.objectKey -notmatch '\.\.')
T 'A10 文件名路径穿越 → 净化且不越界' $nameOk ("code={0} fileName={1}" -f $r.Code, $r.Json.data.fileName)
$evilMaterial = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }

$r = Upload (Join-Path $fixtures 'sort.pdf') 999999 $teacherTk
T 'A11 课程不存在 → 404' ($r.Code -eq 404) ("code={0} msg={1}" -f $r.Code, $r.Msg)

$deadCourse = NewCourse "F4验收-已删课程-$runTag" 'teacher' '4'
SqlExec "UPDATE exam_course SET is_deleted=1 WHERE id=$deadCourse"
$r = Upload (Join-Path $fixtures 'sort.pdf') $deadCourse $teacherTk
T 'A12 课程已删除 → 404' ($r.Code -eq 404) ("code={0} msg={1}" -f $r.Code, $r.Msg)

$r = Upload (Join-Path $fixtures 'sort.pdf') $courseA $teacherTk
T 'A13 非本人课程 → 403' ($r.Code -eq 403) ("code={0} msg={1}" -f $r.Code, $r.Msg)

$r = Upload (Join-Path $fixtures 'sort.pdf') $courseT $teacherTk
$m1 = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
$doc1 = if ($r.Json -and $r.Json.data) { [string]$r.Json.data.docId } else { '' }
T 'A14 合法 PDF 上传 → 200 + QUEUED' ($r.Code -eq 200 -and $m1 -gt 0 -and $r.Json.data.status -in @('QUEUED', 'PARSING', 'INDEXING', 'SUCCESS')) ("code={0} id={1} status={2}" -f $r.Code, $m1, $r.Json.data.status)

$r = Upload (Join-Path $fixtures 'sort.docx') $courseT $teacherTk '课小喵课件（中文名）.docx'
$mCn = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
T 'A15 中文文件名 → 成功且保留中文' ($r.Code -eq 200 -and $r.Json.data.fileName -match '中文名') ("code={0} fileName={1}" -f $r.Code, $r.Json.data.fileName)

# ---------- B. 任务状态机（10） ----------
$st = WaitMaterial $m1 $teacherTk 'SUCCESS' 180
T 'B1 3 分钟内解析完成 → SUCCESS' ($st -eq 'SUCCESS') ("status={0}" -f $st)

$chunks = ChunkCount $doc1
$idx = [string](Sql "SELECT GROUP_CONCAT(chunk_index ORDER BY chunk_index) FROM kb_chunk WHERE doc_id='$doc1'" | Select-Object -First 1)
$expectIdx = if ($chunks -gt 0) { (0..($chunks - 1)) -join ',' } else { '' }
T 'B2 切片落库且序号从 0 连续' ($chunks -gt 0 -and $idx -eq $expectIdx) ("chunks={0} idx={1}" -f $chunks, $idx)

$qn = WaitQdrantCount $doc1 $chunks 90
T 'B3 Qdrant 向量数与切片一致' ($qn -eq $chunks -and $qn -gt 0) ("qdrant={0} chunks={1}" -f $qn, $chunks)

$r = Http 'POST' "/course/material/$m1/reindex" $teacherTk ''
$st = WaitMaterial $m1 $teacherTk 'SUCCESS' 180
Start-Sleep -Seconds 2
$chunks2 = ChunkCount $doc1
$qn2 = QdrantCount $doc1
T 'B4 重建幂等：切片与向量不翻倍' ($st -eq 'SUCCESS' -and $chunks2 -eq $chunks -and $qn2 -eq $qn) ("status={0} chunks {1}->{2} qdrant {3}->{4}" -f $st, $chunks, $chunks2, $qn, $qn2)

$taskCount = [int](Sql "SELECT COUNT(*) FROM kb_task WHERE material_id=$m1" | Select-Object -First 1)
$ver1 = [int](Sql "SELECT version FROM course_material WHERE id=$m1" | Select-Object -First 1)
T 'B5 重建新增任务记录且课件版本不变' ($taskCount -ge 2 -and $ver1 -eq 1) ("tasks={0} version={1}" -f $taskCount, $ver1)

$r = Upload (Join-Path $fixtures 'corrupt.pdf') $courseT $teacherTk
$mBad = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
$st = WaitMaterial $mBad $teacherTk 'FAILED' 180
$d = Http 'GET' "/course/material/$mBad" $teacherTk
$errMsg = ''
if ($d.Json -and $d.Json.data) { $errMsg = [string]$d.Json.data.errorMsg }
T 'B6 损坏 PDF → FAILED 且带失败原因' ($st -eq 'FAILED' -and $errMsg.Length -gt 0) ("status={0} err={1}" -f $st, $errMsg)

$r = ReplaceFile $mBad (Join-Path $fixtures 'sort.pdf') $teacherTk
$st = WaitMaterial $mBad $teacherTk 'SUCCESS' 180
$ver2 = [int](Sql "SELECT version FROM course_material WHERE id=$mBad" | Select-Object -First 1)
$chunksFix = ChunkCount ([string](Sql "SELECT doc_id FROM course_material WHERE id=$mBad" | Select-Object -First 1))
T 'B7 替换损坏文件后重建成功且 version+1' ($r.Code -eq 200 -and $st -eq 'SUCCESS' -and $ver2 -eq 2 -and $chunksFix -gt 0) ("code={0} status={1} version={2} chunks={3}" -f $r.Code, $st, $ver2, $chunksFix)

if (-not $SkipFault) {
    $origYaml = NacosGet 'kxm-course.yaml'
    if ($origYaml -match 'base-url:') {
        $badYaml = $origYaml -replace '(base-url:\s*)\S+', '${1}http://127.0.0.1:9'
        $null = NacosPublish 'kxm-course.yaml' $badYaml
        Start-Sleep -Seconds 4
        $r = Upload (Join-Path $fixtures 'sort.pdf') $courseT $teacherTk
        $mFault = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
        $st = WaitMaterial $mFault $teacherTk 'FAILED' 180
        $null = NacosPublish 'kxm-course.yaml' $origYaml
        Start-Sleep -Seconds 4
        $null = Http 'POST' "/course/material/$mFault/reindex" $teacherTk ''
        $st2 = WaitMaterial $mFault $teacherTk 'SUCCESS' 180
        T 'B8 AI 服务不可达 → FAILED；恢复后重试成功' ($st -eq 'FAILED' -and $st2 -eq 'SUCCESS') ("first={0} retry={1}" -f $st, $st2)
    } else {
        T 'B8 AI 服务不可达 → FAILED；恢复后重试成功' $false 'Nacos 配置缺少 kxm.ai.base-url，无法注入'
    }
} else {
    Write-Host '[SKIP] B8 AI 不可达注入（-SkipFault）' -ForegroundColor Yellow
}

$jobs = @()
1..2 | ForEach-Object {
    $jobs += Start-Process -FilePath 'curl.exe' -PassThru -WindowStyle Hidden -ArgumentList @(
        '-s', '-o', 'NUL', '-X', 'POST', "$gw/course/material/$m1/reindex", '-H', "Authorization: Bearer $teacherTk")
}
foreach ($j in $jobs) { $null = $j.WaitForExit(30000) }
Start-Sleep -Milliseconds 800
$running = [int](Sql "SELECT COUNT(*) FROM kb_task WHERE material_id=$m1 AND status IN ('QUEUED','PARSING','INDEXING')" | Select-Object -First 1)
$st = WaitMaterial $m1 $teacherTk 'SUCCESS' 180
Start-Sleep -Seconds 2
$chunks3 = ChunkCount $doc1
T 'B9 并发两次重建：同时跑的任务 <=1 且切片不翻倍' ($running -le 1 -and $st -eq 'SUCCESS' -and $chunks3 -eq $chunks) ("running={0} status={1} chunks={2}" -f $running, $st, $chunks3)

# ---------- C. 删除与下载（9） ----------
$r = Upload (Join-Path $fixtures 'sort.pptx') $courseT $teacherTk
$m3 = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
$doc3 = if ($r.Json -and $r.Json.data) { [string]$r.Json.data.docId } else { '' }
$st3 = WaitMaterial $m3 $teacherTk 'SUCCESS' 180

$r = Http 'GET' "/course/material/page?courseId=$courseT" $teacherTk
$found = $false
if ($r.Json -and $r.Json.data -and $r.Json.data.list) { $found = @($r.Json.data.list | Where-Object { [long]$_.id -eq $m3 }).Count -eq 1 }
T 'C1 课件列表包含刚上传的 PPTX' ($r.Code -eq 200 -and $found -and $st3 -eq 'SUCCESS') ("code={0} status={1}" -f $r.Code, $st3)

$u = Http 'GET' "/course/material/$m3/url" $teacherTk
$url = if ($u.Json -and $u.Json.data) { [string]$u.Json.data.url } else { '' }
$sz = 0; $httpCode = 0
if ($url) {
    $tmpf = [IO.Path]::GetTempFileName()
    try {
        $httpCode = [int](& curl.exe -s -o $tmpf -w '%{http_code}' $url)
        if (Test-Path $tmpf) { $sz = (Get-Item $tmpf).Length }
    } finally { Remove-Item $tmpf -Force -ErrorAction SilentlyContinue }
}
$dbSize = [long](Sql "SELECT size_bytes FROM course_material WHERE id=$m3" | Select-Object -First 1)
T 'C2 预签名 URL 可下载且大小一致' ($u.Code -eq 200 -and $httpCode -eq 200 -and $sz -eq $dbSize -and $sz -gt 0) ("code={0} http={1} size={2} db={3}" -f $u.Code, $httpCode, $sz, $dbSize)

if ($url -match 'X-Amz-Signature=([0-9a-fA-F]+)') {
    $sig = $Matches[1]
    $bad = $url.Replace("X-Amz-Signature=$sig", ("X-Amz-Signature=" + $sig.Substring(0, $sig.Length - 2) + '00'))
    $badCode = [int](& curl.exe -s -o NUL -w '%{http_code}' $bad)
    T 'C3 篡改签名 URL → 拒绝（非 200）' ($badCode -ne 200) ("http={0}" -f $badCode)
} else {
    T 'C3 篡改签名 URL → 拒绝（非 200）' $false 'URL 不含 X-Amz-Signature'
}

$r = Http 'DELETE' "/course/material/$m3" $teacherTk
T 'C4 删除课件 → 200' ($r.Code -eq 200) ("code={0} msg={1}" -f $r.Code, $r.Msg)

$r = Http 'GET' "/course/material/page?courseId=$courseT" $teacherTk
$still = $false
if ($r.Json -and $r.Json.data -and $r.Json.data.list) { $still = @($r.Json.data.list | Where-Object { [long]$_.id -eq $m3 }).Count -gt 0 }
T 'C5 删除后列表不再出现' ($r.Code -eq 200 -and -not $still) ("code={0} stillThere={1}" -f $r.Code, $still)

$r = Http 'GET' "/course/material/$m3/url" $teacherTk
T 'C6 删除后取下载链接 → 404' ($r.Code -eq 404) ("code={0}" -f $r.Code)

$qn3 = WaitQdrantCount $doc3 0 90
T 'C7 删除后 Qdrant 向量清零' ($qn3 -eq 0) ("qdrant={0}" -f $qn3)

$r = Http 'DELETE' "/course/material/$m3" $teacherTk
T 'C8 重复删除 → 404' ($r.Code -eq 404) ("code={0}" -f $r.Code)

$r = Http 'DELETE' "/course/material/$m1" $studentTk
T 'C9 学生删除 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

$r = Http 'GET' '/course/material/99999999/url' $teacherTk
T 'C10 不存在的课件 → 404' ($r.Code -eq 404) ("code={0}" -f $r.Code)

# ---------- D. 越权（6） ----------
$r = Http 'GET' "/course/material/page?courseId=$courseA" $teacherTk
T 'D1 教师读他人课程课件列表 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

$r = Http 'POST' "/course/material/$m1/reindex" $previewTk ''
T 'D2 preview 重建 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

$r = Http 'DELETE' "/course/material/$m1" $previewTk
T 'D3 preview 删除 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

$r = Http 'GET' "/course/material/page?courseId=$courseT" $previewTk
T 'D4 preview 非成员读课件 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

$r = Http 'GET' "/course/material/page?courseId=$courseT" $adminTk
T 'D5 管理员读任意课程课件 → 200' ($r.Code -eq 200) ("code={0}" -f $r.Code)

$r = Http 'GET' '/course/inner/kb/health' $adminTk
T 'D6 inner 接口经网关不可达' ($r.Status -in @(401, 403, 404) -or $r.Code -in @(401, 403, 404)) ("http={0} code={1}" -f $r.Status, $r.Code)

# ---------- E. 一致性 / 边界数据（4） ----------
$r = Http 'GET' "/course/material/page?courseId=$courseA" $studentTk
T 'E1 学生读未加入课程 → 403' ($r.Code -eq 403) ("code={0}" -f $r.Code)

$r = Upload (Join-Path $fixtures 'sort.pdf') $courseOff $teacherTk
$mOff = if ($r.Json -and $r.Json.data) { [long]$r.Json.data.id } else { 0 }
$rS = Http 'GET' "/course/material/page?courseId=$courseOff" $studentTk
$rT = Http 'GET' "/course/material/page?courseId=$courseOff" $teacherTk
T 'E2 下架课程：成员学生 403 / 归属教师 200' ($rS.Code -eq 403 -and $rT.Code -eq 200) ("student={0} teacher={1}" -f $rS.Code, $rT.Code)

$stCn = WaitMaterial $mCn $teacherTk 'SUCCESS' 180
$chunkCn = ChunkCount ([string](Sql "SELECT doc_id FROM course_material WHERE id=$mCn" | Select-Object -First 1))
T 'E3 DOCX 解析出多个切片' ($stCn -eq 'SUCCESS' -and $chunkCn -ge 2) ("status={0} chunks={1}" -f $stCn, $chunkCn)

$u = Http 'GET' "/course/material/$m1/url" $teacherTk
$objLen = -1
if ($u.Json -and $u.Json.data) {
    $tmpf = [IO.Path]::GetTempFileName()
    try {
        $null = & curl.exe -s -o $tmpf -w '%{http_code}' ([string]$u.Json.data.url)
        if (Test-Path $tmpf) { $objLen = (Get-Item $tmpf).Length }
    } finally { Remove-Item $tmpf -Force -ErrorAction SilentlyContinue }
}
$dbSize1 = [long](Sql "SELECT size_bytes FROM course_material WHERE id=$m1" | Select-Object -First 1)
T 'E4 MinIO 对象存在且与记录大小一致' ($objLen -eq $dbSize1 -and $objLen -gt 0) ("minio={0} db={1}" -f $objLen, $dbSize1)

# ---------- 收尾 ----------
CleanupCourses
Write-Host ''
Write-Host ("RESULT: {0} passed, {1} failed" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { exit 1 }
