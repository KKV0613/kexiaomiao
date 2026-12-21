# A4 核心接口验收：问小喵 RAG 问答（演示课程《数据结构》已入库 sort.pdf）
# 覆盖：演示课件已入库 / 课件内问答带 [n] 引用 / 课件外低分拒答 / 学生 AI 越权 403
param([long]$CourseId = 2898)
$ErrorActionPreference = 'Stop'

$gw = 'http://127.0.0.1:8899/api'
$pass = 0
$fail = 0

function T([string]$name, [bool]$ok, [string]$detail = '') {
    if ($ok) {
        Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green
        $script:pass++
    } else {
        Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red
        $script:fail++
    }
}

function Login([string]$username, [string]$password) {
    $body = @{ username = $username; password = $password } | ConvertTo-Json
    $r = Invoke-RestMethod -Uri "$gw/auth/login" -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 15
    if ($r.code -ne 200) { throw "登录失败：$username $($r.msg)" }
    return $r.data.token
}

function Qa([string]$token, [string]$question) {
    $body = @{ question = $question; course_id = $CourseId; history = @() } | ConvertTo-Json -Depth 5
    return Invoke-RestMethod -Uri "$gw/ai/v1/qa" -Method Post `
        -ContentType 'application/json' -Headers @{ Authorization = "Bearer $token" } `
        -Body $body -TimeoutSec 150
}

$teacher = Login 'T30101' 'kxm123456'
$student = Login '23301101' 'kxm123456'

# M1 演示课件已入库（前端「查看课程与课件」与问答数据来源一致）
$mat = Invoke-RestMethod -Uri "$gw/course/material/page?courseId=$CourseId&pageNum=1&pageSize=10" `
    -Headers @{ Authorization = "Bearer $teacher" } -TimeoutSec 20
$list = @($mat.data.list)
$ready = $list | Where-Object { $_.status -eq 'SUCCESS' -and [int]$_.chunkCount -gt 0 } | Select-Object -First 1
T 'M1 演示课件已解析入库' ($null -ne $ready) $(if ($ready) { "file=$($ready.fileName) chunks=$($ready.chunkCount)" } else { '未找到 SUCCESS 课件' })

# C1 学生端问小喵只拿到已加入课程（不把未加入课程放进下拉，避免 403 红色报错）
$allCourses = Invoke-RestMethod -Uri "$gw/course/page?pageNum=1&pageSize=100" `
    -Headers @{ Authorization = "Bearer $student" } -TimeoutSec 20
$joinedCourses = Invoke-RestMethod -Uri "$gw/course/page?pageNum=1&pageSize=100&joined=true" `
    -Headers @{ Authorization = "Bearer $student" } -TimeoutSec 20
$joinedIds = @($joinedCourses.data.list | ForEach-Object { [long]$_.id })
$allIds = @($allCourses.data.list | ForEach-Object { [long]$_.id })
T 'C1 学生只看到已加入课程（问小喵课程下拉）' (
    $joinedCourses.code -eq 200 -and $joinedIds -contains $CourseId -and ($joinedIds.Count -lt $allIds.Count) `
    -and ($allIds.Count -gt $joinedIds.Count)
) ("joined=$($joinedIds -join ',') all=$($allIds.Count)")

# Q1/Q2 课件内提问：不拒答、带 [n] 引用且可回溯
$r1 = Qa $teacher '冒泡排序的时间复杂度是什么？'
$d1 = $r1.data
$citeCount = @($d1.citations).Count
$citedOk = @($d1.citations | Where-Object { $d1.answer -match ("\[" + $_.index + "\]") }).Count -ge 1
T 'Q1 课件内问答命中并带引用' (
    $r1.code -eq 200 -and $d1.retrieval.refused -eq $false -and $citeCount -ge 1 -and $citedOk
) ("top=$($d1.retrieval.top_score) cites=$citeCount")
T 'Q2 回答包含冒泡排序复杂度要点' ($d1.answer -match '冒泡' -and $d1.answer -match 'O\(n') ("answer=$($d1.answer)")

# S1 流式问答（SSE：meta → delta... → done），学生身份 + 经网关
$types = @(); $sd = $null; $ctype = ''
try {
    $client = [System.Net.Http.HttpClient]::new()
    $client.Timeout = [TimeSpan]::FromSeconds(120)
    $req = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Post, "$gw/ai/v1/qa")
    $req.Headers.Authorization = [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $student)
    $payload = @{ question = '冒泡排序的时间复杂度是什么？'; course_id = $CourseId; history = @(); stream = $true } | ConvertTo-Json -Depth 5
    $req.Content = [System.Net.Http.StringContent]::new($payload, [Text.Encoding]::UTF8, 'application/json')
    $resp = $client.SendAsync($req, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
    $ctype = [string]$resp.Content.Headers.ContentType
    $stream = $resp.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
    $reader = [System.IO.StreamReader]::new($stream, [Text.Encoding]::UTF8)
    while (-not $reader.EndOfStream) {
        $line = $reader.ReadLine()
        if ($line -and $line.StartsWith('data:')) {
            $ev = ($line.Substring(5).Trim() | ConvertFrom-Json)
            $types += [string]$ev.type
            if ($ev.type -eq 'done') { $sd = $ev }
        }
    }
    $reader.Dispose(); $stream.Dispose(); $resp.Dispose(); $client.Dispose()
} catch { }
$deltas = @($types | Where-Object { $_ -eq 'delta' }).Count
T 'S1 流式问答逐段返回并带引用' (
    $ctype -like 'text/event-stream*' -and $deltas -ge 2 -and $null -ne $sd -and @($sd.citations).Count -ge 1 -and $sd.answer -match 'O\(n'
) ("ctype=$($ctype.Split(';')[0]) deltas=$deltas provider=$($sd.provider) cites=$(@($sd.citations).Count)")

# Q3 课件外提问：学生身份可调 /qa，低分直接拒答且无引用
$r2 = Qa $student '今天午饭吃什么比较好？'
$d2 = $r2.data
T 'Q3 课件外问题拒答' (
    $r2.code -eq 200 -and $d2.retrieval.refused -eq $true -and $d2.answer -like '*课件中未涉及*' -and @($d2.citations).Count -eq 0
) ("top=$($d2.retrieval.top_score) refused=$($d2.retrieval.refused)")

# Q4 学生只能调业务问答 /qa，不能直接调底层检索接口
$status = 0
try {
    $body = @{ query = '冒泡排序'; course_id = $CourseId; k = 3 } | ConvertTo-Json
    Invoke-RestMethod -Uri "$gw/ai/v1/rag/search" -Method Post `
        -ContentType 'application/json' -Headers @{ Authorization = "Bearer $student" } -Body $body -TimeoutSec 15 | Out-Null
} catch {
    $status = [int]$_.Exception.Response.StatusCode
}
T 'Q4 学生越权调检索接口被拦 403' ($status -eq 403) ("status=$status")

# D1–D3 学习诊断（学生端「我的学情」）：薄弱题 Top3、无薄弱题、教师无权限
$student2 = Login '23301102' 'kxm123456'
function Diagnosis([string]$token) {
    return Invoke-RestMethod -Uri "$gw/exam/answer/diagnosis?courseId=$CourseId" -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 150
}
$dg2 = Diagnosis $student2
$x2 = $dg2.data
$weak2 = @($x2.weakTop3)
$subjClean = ($weak2.Count -gt 0 -and [string]$weak2[0].subjectName -notmatch '<')
T 'D1 有薄弱题学生诊断：成绩事实 + 薄弱题 Top3 + 课件依据' (
    $dg2.code -eq 200 -and $x2.hasData -eq $true -and $x2.score -eq 77 -and $x2.correctNumber -eq 4 -and $x2.inCorrectNumber -eq 3 `
    -and $weak2.Count -eq 1 -and $weak2[0].questionNo -eq 5 -and $subjClean -and $x2.aiAvailable -eq $true `
    -and -not [string]::IsNullOrWhiteSpace($x2.aiSummary) -and ([string]$x2.aiSummary -notmatch '\[n\]') `
    -and @($x2.courseCitations).Count -ge 1
) ("score=$($x2.score) correct=$($x2.correctNumber) lost=$($x2.inCorrectNumber) weak=$($weak2.Count) Q=$($weak2[0].questionNo) cites=$(@($x2.courseCitations).Count) provider=$($x2.provider)")

$dg1 = Diagnosis $student
$x1 = $dg1.data
T 'D2 无薄弱题学生诊断：正常返回且薄弱题为空' (
    $dg1.code -eq 200 -and $x1.hasData -eq $true -and $x1.score -eq 91 -and $x1.correctNumber -eq 5 -and $x1.inCorrectNumber -eq 2 `
    -and @($x1.weakTop3).Count -eq 0 -and $x1.aiAvailable -eq $true -and -not [string]::IsNullOrWhiteSpace($x1.aiSummary)
) ("score=$($x1.score) correct=$($x1.correctNumber) lost=$($x1.inCorrectNumber) weak=$(@($x1.weakTop3).Count) provider=$($x1.provider)")

$dgT = Diagnosis $teacher
T 'D3 教师调用学生学习诊断被拒 403' ($dgT.code -eq 403) ("code=$($dgT.code) msg=$($dgT.msg)")

# D4 学情首屏事实快读：withAi=false 不调用模型，毫秒级返回成绩事实
$sw = [Diagnostics.Stopwatch]::StartNew()
$dgFast = Invoke-RestMethod -Uri "$gw/exam/answer/diagnosis?courseId=$CourseId&withAi=false" `
    -Headers @{ Authorization = "Bearer $student2" } -TimeoutSec 30
$sw.Stop()
$xf = $dgFast.data
T 'D4 学情事实快读（不自动调用大模型）' (
    $dgFast.code -eq 200 -and $xf.hasData -eq $true -and $xf.score -eq 77 -and @($xf.weakTop3).Count -eq 1 `
    -and $xf.aiAvailable -eq $false -and [string]::IsNullOrWhiteSpace($xf.aiSummary) -and $sw.ElapsedMilliseconds -lt 5000
) ("ms=$($sw.ElapsedMilliseconds) score=$($xf.score) weak=$(@($xf.weakTop3).Count) aiAvailable=$($xf.aiAvailable)")

# D5 错题追问：第 5 题为什么错，基于个人答案 + 正确答案 + 所选课件
$docIds = @($ready.docId)
$askBody = @{ courseId = $CourseId; questionNo = 5; question = '第 5 题我为什么错？'; history = @(); docIds = $docIds } | ConvertTo-Json -Depth 6
$ask = Invoke-RestMethod -Uri "$gw/exam/answer/diagnosis/ask" -Method Post `
    -ContentType 'application/json' -Headers @{ Authorization = "Bearer $student2" } `
    -Body $askBody -TimeoutSec 150
$aa = $ask.data
T 'D5 错题追问返回解释与课件依据' (
    $ask.code -eq 200 -and -not [string]::IsNullOrWhiteSpace($aa.answer) -and @($aa.courseCitations).Count -ge 1 `
    -and [string]$aa.answer -notmatch '\[n\]' -and [string]$aa.answer -match '第 ?5|排序|稳定|答案|A|D' `
    -and [string]$aa.answer -match '快速排序' -and [string]$aa.answer -match '归并排序'
) ("code=$($ask.code) cites=$(@($aa.courseCitations).Count) provider=$($aa.provider) answer=$($aa.answer)")

# D6 教师不能调用学生错题追问
$askStatus = 0; $askCode = 0
try {
    $askT = Invoke-RestMethod -Uri "$gw/exam/answer/diagnosis/ask" -Method Post `
        -ContentType 'application/json' -Headers @{ Authorization = "Bearer $teacher" } -Body $askBody -TimeoutSec 30
    $askCode = $askT.code
} catch { $askStatus = [int]$_.Exception.Response.StatusCode }
T 'D6 教师调用错题追问被拒 403' (($askCode -eq 403) -or ($askStatus -eq 403)) ("code=$askCode http=$askStatus")

# M2 参考课件范围：按 doc_id 过滤检索；无效 doc_id 不应命中其它课件
function RagSearch([string[]]$ids) {
    $b = @{ query = '冒泡排序的时间复杂度'; course_id = $CourseId; k = 3; doc_ids = $ids } | ConvertTo-Json -Depth 4
    return Invoke-RestMethod -Uri 'http://127.0.0.1:8000/v1/rag/search' -Method Post -ContentType 'application/json' -Body $b -TimeoutSec 60
}
$hitDoc = RagSearch $docIds
$hitNone = RagSearch @('doc-not-exist-0000')
$allDocMatch = (@($hitDoc.data.hits).Count -ge 1) -and (@($hitDoc.data.hits | Where-Object { $_.doc_id -ne $ready.docId }).Count -eq 0)
T 'M2 课件范围 doc_ids 检索过滤生效' (
    $hitDoc.code -eq 200 -and $allDocMatch -and $hitNone.code -eq 200 -and @($hitNone.data.hits).Count -eq 0
) ("selectedHits=$(@($hitDoc.data.hits).Count) bogusHits=$(@($hitNone.data.hits).Count)")

Write-Host ''
Write-Host ("A4-check  {0} passed, {1} failed" -f $pass, $fail)
if ($fail -gt 0) { exit 1 }