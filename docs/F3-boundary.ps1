# F3 边界与异常验收（黑盒，经网关 :8899/api/ai）
# 覆盖：入参异常 / 超长与特殊字符 / 幂等与数据一致性 / 鉴权与越权（学生不能写知识库）
# 用法：powershell -ExecutionPolicy Bypass -File .\docs\F3-boundary.ps1
$ErrorActionPreference = 'Continue'
$gw = 'http://127.0.0.1:8899/api/ai'
$pass = 0; $fail = 0
$C3 = 9931; $C4 = 9932
$IDL = 'f3b-long'; $IDC = 'f3b-change'; $IDT = 'f3b-txn'; $IDS = 'f3b-special'; $IDH = 'f3b-hack'; $IDX = 'f3b-gone'

function T($name, $cond, $detail) {
    if ($cond) { $script:pass++; Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green }
    else { $script:fail++; Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red }
}

function Login($u, $p) {
    $body = @{ username = $u; password = $p } | ConvertTo-Json
    $r = Invoke-RestMethod -Uri 'http://127.0.0.1:8899/api/auth/login' -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 20
    return $r.data.token
}

# 统一返回对象：http 状态码 / 解析后的 json / 原始文本 / 耗时
function HttpCall($method, $url, $jsonText, $token, $timeoutSec = 120) {
    $f = Join-Path $env:TEMP ("f3b-" + [guid]::NewGuid().ToString('N') + ".json")
    $o = $f + ".out"
    $cargs = @('-s', '-o', $o, '-w', '%{http_code}', '-m', "$timeoutSec", '-X', $method, $url)
    if ($null -ne $jsonText) {
        [IO.File]::WriteAllText($f, $jsonText, (New-Object Text.UTF8Encoding $false))
        $cargs += @('-H', 'Content-Type: application/json; charset=utf-8', '--data-binary', "@$f")
    }
    if ($token) { $cargs += @('-H', "Authorization: Bearer $token") }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $code = (& curl.exe @cargs | Out-String).Trim()
    $sw.Stop()
    $raw = ''
    if (Test-Path $o) {
        for ($i = 0; $i -lt 5; $i++) { try { $raw = [IO.File]::ReadAllText($o, [Text.Encoding]::UTF8); break } catch { Start-Sleep -Milliseconds 60 } }
    }
    Remove-Item -LiteralPath $f, $o -Force -ErrorAction SilentlyContinue
    $j = $null
    if ($raw) { try { $j = $raw | ConvertFrom-Json } catch { } }
    return [pscustomobject]@{ http = [int]$code; json = $j; raw = $raw; ms = [int]$sw.ElapsedMilliseconds }
}

function PostJ($path, $obj, $token) { return (HttpCall 'POST' "$gw$path" ($obj | ConvertTo-Json -Depth 8) $token) }

function DelDoc($docId, $token) {
    $r = HttpCall 'DELETE' "$gw/v1/index/$docId" $null $token
    return ($null -ne $r.json -and $r.json.code -eq 200)
}

function GetPoints($token) {
    $h = Invoke-RestMethod -Uri "$gw/health" -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 20
    return $h.kb_points
}

$admin = Login 'admin' 'admin123'
$teacher = Login 'teacher' 'teacher123'
$student = Login 'student' 'student123'
T "登录三种角色" (([bool]$admin) -and ([bool]$teacher) -and ([bool]$student)) "admin/teacher/student ok"

# 先清残留，拿干净基线
foreach ($d in @($IDL, $IDC, $IDT, $IDS, $IDH, $IDX)) { DelDoc $d $admin | Out-Null }
Start-Sleep -Milliseconds 600
$base = [int](GetPoints $admin)
T "基线点数可读" ($base -ge 0) "baseline_points=$base"

Write-Host "`n=== A. 入参异常（坏输入快速明确拒绝，不 500 不空转） ===" -ForegroundColor Cyan
$r = PostJ '/v1/qa' @{ question = ''; course_id = $C3 } $admin
T "A1 qa 空 question → code=400 且快速拒绝" ($r.http -eq 200 -and $r.json.code -eq 400 -and $r.ms -lt 3000) "http=$($r.http) code=$($r.json.code) ms=$($r.ms) msg=$($r.json.msg)"

$r = PostJ '/v1/qa' @{ question = "   `t "; course_id = $C3 } $admin
T "A2 qa 全空白 question → code=400" ($r.http -eq 200 -and $r.json.code -eq 400) "code=$($r.json.code) msg=$($r.json.msg)"

$r = PostJ '/v1/qa' @{ question = '数据库事务是什么' } $admin
T "A3 qa 缺 course_id → HTTP 422 + 统一错误体" ($r.http -eq 422 -and $r.json.code -eq 422 -and [bool]$r.json.msg) "http=$($r.http) code=$($r.json.code) msg=$($r.json.msg)"

$r = HttpCall 'POST' "$gw/v1/qa" '{"question": ' $admin
T "A4 qa 非法 JSON → HTTP 422 + 统一错误体" ($r.http -eq 422 -and $r.json.code -eq 422) "http=$($r.http) code=$($r.json.code) msg=$($r.json.msg)"

$r = PostJ '/v1/index' @{ doc_id = 'f3b-x1'; course_id = $C3; text = '' } $admin
T "A5 index 空 text → code=400" ($null -ne $r.json -and $r.json.code -eq 400 -and $r.json.msg -match 'text') "code=$($r.json.code) msg=$($r.json.msg)"

$r = PostJ '/v1/index' @{ doc_id = '   '; course_id = $C3; text = '事务' } $admin
T "A6 index 全空格 doc_id → code=400" ($null -ne $r.json -and $r.json.code -eq 400 -and $r.json.msg -match 'doc_id') "code=$($r.json.code) msg=$($r.json.msg)"

$r = HttpCall 'POST' "$gw/v1/index" '{"course_id":9931,"text":"事务"}' $admin
T "A7 index 缺 doc_id → HTTP 422 + 统一错误体" ($r.http -eq 422 -and $r.json.code -eq 422) "http=$($r.http) code=$($r.json.code) msg=$($r.json.msg)"

$r = PostJ '/v1/rag/search' @{ query = '事务'; course_id = $C3; k = -1 } $admin
T "A8 search k=-1 → 422（不得 500 泄露 Qdrant 原始报错）" ($r.http -eq 422 -and $r.json.code -eq 422) "http=$($r.http) code=$($r.json.code) msg=$($r.json.msg)"

$r = PostJ '/v1/rag/search' @{ query = '事务'; course_id = $C3; k = 0 } $admin
T "A9 search k=0 → 422" ($r.http -eq 422 -and $r.json.code -eq 422) "http=$($r.http) code=$($r.json.code)"

$r = PostJ '/v1/rag/search' @{ query = '  '; course_id = $C3 } $admin
T "A10 search 空 query → code=400 且快速拒绝" ($r.http -eq 200 -and $r.json.code -eq 400 -and $r.ms -lt 3000) "code=$($r.json.code) ms=$($r.ms) msg=$($r.json.msg)"

$r = HttpCall 'POST' "$gw/v1/embed" '{"texts":[]}' $admin
T "A11 embed 空列表 → 422 + 统一错误体" ($r.http -eq 422 -and $r.json.code -eq 422) "http=$($r.http) code=$($r.json.code)"

$many = '{"texts":[' + ((1..65 | ForEach-Object { '"a"' }) -join ',') + ']}'
$r = HttpCall 'POST' "$gw/v1/embed" $many $admin
T "A12 embed 65 条（超上限 64）→ 422" ($r.http -eq 422 -and $r.json.code -eq 422) "http=$($r.http) code=$($r.json.code)"

$huge = '数据库' * 500
$r = PostJ '/v1/qa' @{ question = $huge; course_id = $C3 } $admin
T "A13 qa 1500 字超长无关问题 → 200 拒答不 500" ($r.http -eq 200 -and $r.json.code -eq 200 -and $r.json.data.retrieval.refused -eq $true) "code=$($r.json.code) refused=$($r.json.data.retrieval.refused) ms=$($r.ms)"

Write-Host "`n=== B. 边界行为 / 幂等 / 数据一致性 ===" -ForegroundColor Cyan
$para = '数据库事务的隔离级别包括读未提交、读已提交、可重复读和串行化，级别越高并发越低但一致性越强。MVCC 通过版本链实现非锁定读。'
$longText = ($para * 30)
$r = PostJ '/v1/index' @{ doc_id = $IDL; course_id = $C3; title = '长课件'; text = $longText } $admin
$chunksL = $r.json.data.chunks
$p1 = [int](GetPoints $admin)
T "B1 长文切多块并写库（点数增量=块数）" ($r.json.code -eq 200 -and $chunksL -ge 4 -and $p1 -eq ($base + $chunksL)) "chars=$($longText.Length) chunks=$($chunksL) points=$p1 base=$base"

$r = PostJ '/v1/rag/search' @{ query = '事务隔离级别与 MVCC'; course_id = $C3; k = 5 } $admin
T "B2 长文可检索命中" ($r.json.code -eq 200 -and $r.json.data.hits.Count -ge 1 -and $r.json.data.hits[0].doc_id -eq $IDL) "top=$($r.json.data.hits[0].doc_id) score=$([math]::Round($r.json.data.hits[0].score,3))"

# 同 doc 先长后短重索引：旧块不能残留
$r1 = PostJ '/v1/index' @{ doc_id = $IDC; course_id = $C3; title = '变短'; text = ($para * 10) } $admin
$cA = $r1.json.data.chunks
$r2 = PostJ '/v1/index' @{ doc_id = $IDC; course_id = $C3; title = '变短'; text = '短文本：事务的四大特性是原子性、一致性、隔离性与持久性。' } $admin
$cB = $r2.json.data.chunks
$p2 = [int](GetPoints $admin)
T "B3 同 doc 由长改短重索引：旧块不残留" ($cA -ge 2 -and $cB -eq 1 -and $p2 -eq ($base + $chunksL + $cB)) "长=$cA 短=$cB points=$p2 期望=$($base + $chunksL + $cB)"

$delMiss = DelDoc $IDX $admin
$p3 = [int](GetPoints $admin)
T "B4 删除不存在的文档：幂等 200 且点数不变" ($delMiss -and $p3 -eq $p2) "deleted=$delMiss points=$p3"

$sp = '课件注记：[9] “中文引号” "英文双引号" ''单引号'' `反引号` emoji😀 制表	结束 —— 事务 ACID。'
$r = PostJ '/v1/index' @{ doc_id = $IDS; course_id = $C3; title = '特殊字符'; text = $sp } $admin
T "B5 文本含引号/emoji/[9] 仍可索引" ($r.json.code -eq 200 -and $r.json.data.chunks -ge 1) "code=$($r.json.code) chunks=$($r.json.data.chunks)"
$s = PostJ '/v1/rag/search' @{ query = '特殊字符 课件注记 引号 emoji 事务'; course_id = $C3; k = 3 } $admin
T "B6 特殊字符文档可被检索且文本还原" ($s.json.code -eq 200 -and @($s.json.data.hits | Where-Object { $_.doc_id -eq $IDS }).Count -ge 1) "hits=$($s.json.data.hits.Count)"

$r = PostJ '/v1/qa' @{ question = '数据库事务的 ACID 特性是什么'; course_id = 999999 } $admin
T "B7 qa 不存在的课程号 → 200 拒答（hits=0）" ($r.json.code -eq 200 -and $r.json.data.retrieval.refused -eq $true -and $r.json.data.retrieval.hits -eq 0) "refused=$($r.json.data.retrieval.refused) hits=$($r.json.data.retrieval.hits)"

$docT = "数据库事务是指作为单个逻辑工作单元执行的一系列操作。事务具有四个特性：原子性、一致性、隔离性、持久性，简称 ACID。`n" +
        "原子性指事务中的操作要么全部完成，要么全部不做，不允许停在中间状态。一致性指事务执行前后数据库都必须处于一致状态，例如转账前后两个账户的总额不变。`n" +
        "隔离性指并发执行的事务之间互不干扰，一个事务的中间状态对别的事务不可见。持久性指事务一旦提交，对数据库的修改就是永久的，即使系统崩溃也不会丢失。`n" +
        "事务隔离级别包括读未提交、读已提交、可重复读和串行化四种。级别越高，并发性能越低，但一致性越强。`n" +
        "在 MySQL 的 InnoDB 引擎中，默认隔离级别是可重复读，通过多版本并发控制（MVCC）实现非锁定读，减少读写冲突。`n" +
        "事务的提交使用 redo 日志保证持久性，崩溃恢复时按 redo 日志重放已提交但未落盘的数据；回滚则依赖 undo 日志恢复旧值。"
$r = PostJ '/v1/index' @{ doc_id = $IDT; course_id = $C4; title = '数据库事务'; text = $docT } $admin
$hist = @()
for ($i = 0; $i -lt 14; $i++) {
    $hist += @{ role = 'user'; content = '数据库事务有哪四个特性？' }
    $hist += @{ role = 'assistant'; content = '原子性、一致性、隔离性、持久性。' }
}
$hist += @{ role = 'user'; content = '数据库事务的四个特性是什么' }
$r = PostJ '/v1/qa' @{ question = '其中持久性是什么意思'; course_id = $C4; history = $hist } $admin
T "B8 qa 30 条历史 + 指代性追问 → 改写并命中" ($r.json.code -eq 200 -and $r.json.data.retrieval.refused -eq $false -and [bool]$r.json.data.retrieval.rewritten_query) "hist=$($hist.Count) rewritten=$($r.json.data.retrieval.rewritten_query) score=$([math]::Round($r.json.data.retrieval.top_score,3))"

$ok1 = DelDoc $IDL $admin; $ok2 = DelDoc $IDC $admin; $ok3 = DelDoc $IDS $admin; $ok4 = DelDoc $IDT $admin
Start-Sleep -Milliseconds 800
$after = [int](GetPoints $admin)
T "B9 清理后回到基线" ($after -eq $base) "points=$after base=$base del=$ok1/$ok2/$ok3/$ok4"

Write-Host "`n=== C. 鉴权与越权（角色分离） ===" -ForegroundColor Cyan
$r = HttpCall 'POST' "$gw/v1/rag/search" '{"query":"事务","course_id":9931}' $null
T "C1 无 token 调 AI 接口 → 401" ($r.http -eq 401 -and $r.json.code -eq 401) "http=$($r.http)"

$r = HttpCall 'POST' "$gw/v1/rag/search" '{"query":"事务","course_id":9931}' 'abc.def.ghi'
T "C2 伪造 token → 401" ($r.http -eq 401) "http=$($r.http)"

$r = HttpCall 'GET' "$gw/health" $null $null
T "C3 /api/ai/health 白名单 → 200" ($r.http -eq 200 -and $r.json.status -eq 'UP') "http=$($r.http) status=$($r.json.status)"

$r = PostJ '/v1/qa' @{ question = '今天午饭吃什么'; course_id = $C3 } $student
T "C4 学生 token 调 /v1/qa → 允许（200 拒答）" ($r.http -eq 200 -and $r.json.code -eq 200) "http=$($r.http) code=$($r.json.code)"

$r = PostJ '/v1/index' @{ doc_id = $IDH; course_id = $C3; title = '越权'; text = '学生不应该能写入知识库' } $student
T "C5 学生 token 写知识库 /v1/index → 403" ($r.http -eq 403 -and $r.json.code -eq 403) "http=$($r.http) code=$($r.json.code)"

$r = HttpCall 'DELETE' "$gw/v1/index/$IDH" $null $student
T "C6 学生 token 删知识库 → 403" ($r.http -eq 403 -and $r.json.code -eq 403) "http=$($r.http) code=$($r.json.code)"

$r = HttpCall 'POST' "$gw/v1/chat" '{"messages":[{"role":"user","content":"hi"}]}' $student
T "C7 学生 token 直调 /v1/chat → 403" ($r.http -eq 403 -and $r.json.code -eq 403) "http=$($r.http) code=$($r.json.code)"

$r = PostJ '/v1/rag/search' @{ query = '事务'; course_id = $C3; k = 1 } $teacher
T "C8 教师 token 调检索 → 允许" ($r.http -eq 200 -and $r.json.code -eq 200) "http=$($r.http) code=$($r.json.code)"

# 万一 C5 越权成功写进去了，兜底清掉
DelDoc $IDH $admin | Out-Null
Start-Sleep -Milliseconds 500
$end = [int](GetPoints $admin)
T "C9 结尾点数与基线一致（无越权写入残留）" ($end -eq $base) "points=$end base=$base"

Write-Host "`nRESULT: $pass passed, $fail failed" -ForegroundColor Cyan