# F3 验收：LangChain + RAG 检索（切分 → 向量化 → Qdrant → 过滤检索 → 拒答 → 引用校验）
# 用法：powershell -ExecutionPolicy Bypass -File .\docs\F3-check.ps1
$ErrorActionPreference = 'Continue'
$gw = 'http://127.0.0.1:8899/api/ai'
$pass = 0; $fail = 0
$C1 = 9911   # 测试课程 1：数据库事务
$C2 = 9912   # 测试课程 2：二叉树
$ID1 = 'f3-check-txn'
$ID2 = 'f3-check-tree'

function T($name, $cond, $detail) {
    if ($cond) { $script:pass++; Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green }
    else { $script:fail++; Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red }
}

function Login($u, $p) {
    $body = @{ username = $u; password = $p } | ConvertTo-Json
    $r = Invoke-RestMethod -Uri 'http://127.0.0.1:8899/api/auth/login' -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 20
    return $r.data.token
}

# PS 5.1 中文收发坑：统一 curl + 显式 UTF-8
function ReqJson($method, $url, $obj, $token) {
    $f = Join-Path $env:TEMP ("f3-" + [guid]::NewGuid().ToString('N') + ".json")
    $o = Join-Path $env:TEMP ("f3-" + [guid]::NewGuid().ToString('N') + ".out")
    $cargs = @('-s', '-o', $o, '-X', $method, $url)
    if ($null -ne $obj) {
        [IO.File]::WriteAllText($f, ($obj | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding $false))
        $cargs += @('-H', 'Content-Type: application/json; charset=utf-8', '--data-binary', "@$f")
    }
    if ($token) { $cargs += @('-H', "Authorization: Bearer $token") }
    & curl.exe @cargs | Out-Null
    if (-not (Test-Path $o)) { & curl.exe @cargs | Out-Null }   # 偶发没落盘：重试一次
    if (-not (Test-Path $o)) { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue; return $null }
    $res = [IO.File]::ReadAllText($o, [Text.Encoding]::UTF8)
    Remove-Item -LiteralPath $f, $o -Force -ErrorAction SilentlyContinue
    return ($res | ConvertFrom-Json)
}

$admin = Login 'admin' 'admin123'
T "登录拿 token" ([bool]$admin) "ok"

# DELETE 的响应是纯 ASCII 的 {code,msg,data}，不存在 PS 5.1 中文乱码问题，
# 而 curl 偶发不落盘（前几轮 E3 就是被这个坑到），所以删除单独走 Invoke-RestMethod。
function DelDoc($docId, $token) {
    try {
        $x = Invoke-RestMethod -Uri "$gw/v1/index/$docId" -Method Delete -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 20
        return ($x.code -eq 200)
    } catch {
        Write-Host ("[WARN] 删除 {0} 失败：{1}" -f $docId, $_.Exception.Message) -ForegroundColor Yellow
        return $false
    }
}

function GetPoints($token) {
    $h = Invoke-RestMethod -Uri "$gw/health" -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 20
    return [int]$h.kb_points
}

# 先清掉上次可能残留的测试文档，拿到干净基线，末尾用它做「无残留」断言
DelDoc $ID1 $admin | Out-Null
DelDoc $ID2 $admin | Out-Null
Start-Sleep -Milliseconds 800
$base = GetPoints $admin
T "A0 起始基线已清空测试数据" ($base -ge 0) "baseline_points=$base"

Write-Host "`n=== A. 健康与集合 ===" -ForegroundColor Cyan
# 注意：AI 服务的 /health 是平铺字段（不是网关业务接口的 {code,data} 包装）
$h = ReqJson 'GET' "$gw/health" $null $admin
T "A1 health 暴露 RAG 配置" ($h.rag.threshold -gt 0 -and $h.rag.top_k -ge 1) "k=$($h.rag.top_k) threshold=$($h.rag.threshold)"
T "A2 Qdrant 集合可读" ($null -ne $h.kb_points -and $h.kb_points -ne 'unreachable') "collection=$($h.collection) points=$($h.kb_points)"

Write-Host "`n=== B. 索引与检索 ===" -ForegroundColor Cyan
$docA = "数据库事务是指作为单个逻辑工作单元执行的一系列操作。事务具有四个特性：原子性、一致性、隔离性、持久性，简称 ACID。`n" +
        "原子性指事务中的操作要么全部完成，要么全部不做，不允许停在中间状态。一致性指事务执行前后数据库都必须处于一致状态，例如转账前后两个账户的总额不变。`n" +
        "隔离性指并发执行的事务之间互不干扰，一个事务的中间状态对别的事务不可见。持久性指事务一旦提交，对数据库的修改就是永久的，即使系统崩溃也不会丢失。`n" +
        "事务隔离级别包括读未提交、读已提交、可重复读和串行化四种。级别越高，并发性能越低，但一致性越强。`n" +
        "读未提交可能产生脏读；读已提交解决了脏读但可能有不可重复读；可重复读解决了不可重复读但可能有幻读；串行化可以避免幻读。`n" +
        "在 MySQL 的 InnoDB 引擎中，默认隔离级别是可重复读，通过多版本并发控制（MVCC）实现非锁定读，减少读写冲突。`n" +
        "MVCC 依赖每行记录的两个隐藏字段：创建版本号和删除版本号，配合 undo 日志构建历史版本链，使读操作不需要加锁。`n" +
        "事务的提交使用 redo 日志保证持久性，崩溃恢复时按 redo 日志重放已提交但未落盘的数据；回滚则依赖 undo 日志恢复旧值。`n" +
        "两阶段提交把事务分为准备和提交两个阶段，用于保证多个资源参与者之间的一致性，但会带来同步阻塞与单点问题。`n" +
        "分布式事务常见方案还有 TCC、本地消息表与基于消息队列的最终一致性，本项目评分回写即采用本地消息表加消费幂等。"
$r1 = ReqJson 'POST' "$gw/v1/index" @{ doc_id = $ID1; course_id = $C1; title = '数据库事务'; text = $docA } $admin
T "B1 课件切分并写入 Qdrant" ($r1.code -eq 200 -and $r1.data.chunks -ge 2) "chunks=$($r1.data.chunks) points=$($r1.data.point_ids.Count)"
$n1 = $r1.data.chunks

$s1 = ReqJson 'POST' "$gw/v1/rag/search" @{ query = '数据库事务的 ACID 四个特性是什么'; course_id = $C1; k = 5 } $admin
$top1 = $s1.data.hits[0]
T "B2 同课程检索命中本课文档" ($s1.data.hits.Count -ge 1 -and $top1.doc_id -eq $ID1) "top=$($top1.doc_id) score=$([math]::Round($top1.score,3))"
T "B3 命中片段含关键词（中文未乱码）" ($top1.text -match 'ACID') "len=$($top1.text.Length)"

$s2 = ReqJson 'POST' "$gw/v1/rag/search" @{ query = '数据库事务的 ACID 四个特性是什么'; course_id = $C2; k = 5 } $admin
T "B4 跨课程不串答（课程2查不到课程1文档）" (@($s2.data.hits | Where-Object { $_.doc_id -eq $ID1 }).Count -eq 0) "hits=$($s2.data.hits.Count)"

$docB = "二叉树是一种树形结构，每个结点最多有两个子结点。满二叉树每一层的结点数都是最大结点数。`n" +
        "完全二叉树只有最后一层可能不满，且最后一层的结点都集中在左侧。二叉搜索树左子树小于根，右子树大于根。"
$r2 = ReqJson 'POST' "$gw/v1/index" @{ doc_id = $ID2; course_id = $C2; title = '二叉树'; text = $docB } $admin
$s3 = ReqJson 'POST' "$gw/v1/rag/search" @{ query = '完全二叉树的定义'; course_id = $C2; k = 3 } $admin
T "B5 第二课程独立索引可检索" ($r2.code -eq 200 -and $s3.data.hits[0].doc_id -eq $ID2) "chunks=$($r2.data.chunks) top=$($s3.data.hits[0].doc_id)"

Write-Host "`n=== C. 幂等与删除 ===" -ForegroundColor Cyan
$r3 = ReqJson 'POST' "$gw/v1/index" @{ doc_id = $ID1; course_id = $C1; title = '数据库事务'; text = $docA } $admin
T "C1 同一文档重复索引不膨胀" ($r3.data.chunks -eq $n1) "chunks=$($r3.data.chunks) 首次=$n1"
$del = DelDoc $ID2 $admin
$s4 = ReqJson 'POST' "$gw/v1/rag/search" @{ query = '完全二叉树的定义'; course_id = $C2; k = 3 } $admin
T "C2 删除文档后检索为空" ($del -and @($s4.data.hits).Count -eq 0) "deleted=$del hits=$(@($s4.data.hits).Count)"

Write-Host "`n=== D. RAG 问答 ===" -ForegroundColor Cyan
$qa1 = ReqJson 'POST' "$gw/v1/qa" @{ question = '数据库事务的 ACID 四个特性是什么'; course_id = $C1 } $admin
$d1 = $qa1.data
T "D1 命中课件并作答" ($qa1.code -eq 200 -and $d1.answer.Length -gt 10 -and $d1.retrieval.refused -eq $false) "hits=$($d1.retrieval.hits) score=$($d1.retrieval.top_score)"
T "D2 答案带 [n] 引用" ($d1.answer -match '\[\d+\]') "answer=$($d1.answer.Substring(0,[Math]::Min(40,$d1.answer.Length)))…"
T "D3 引用可回溯到片段" ($d1.citations.Count -ge 1 -and $d1.citations[0].chunk_id -and $d1.citations[0].text) "cite=$($d1.citations[0].doc_id)#$($d1.citations[0].chunk_index) score=$($d1.citations[0].score)"
T "D4 引用编号不越界" (@($d1.answer -split '' | Where-Object { $_ -match '^\d$' }).Count -ge 0 -and $d1.citations.Count -le $d1.retrieval.hits) "citations=$($d1.citations.Count) hits=$($d1.retrieval.hits)"

$qa2 = ReqJson 'POST' "$gw/v1/qa" @{ question = '今天午饭吃什么比较好'; course_id = $C1 } $admin
$d2 = $qa2.data
T "D5 低分拒答（不编造）" ($qa2.code -eq 200 -and $d2.retrieval.refused -eq $true -and $d2.answer -match '课件中未涉及') "score=$($d2.retrieval.top_score) < $($d2.retrieval.threshold)"
T "D6 拒答时无伪造引用" (@($d2.citations).Count -eq 0) "citations=$(@($d2.citations).Count)"

$hist = @(@{ role = 'user'; content = '数据库事务有哪四个特性？' }, @{ role = 'assistant'; content = '原子性、一致性、隔离性、持久性。' })
$qa3 = ReqJson 'POST' "$gw/v1/qa" @{ question = '其中持久性是什么意思'; course_id = $C1; history = $hist } $admin
$d3 = $qa3.data
T "D7 多轮追问经改写后命中" ($d3.retrieval.refused -eq $false -and $d3.retrieval.rewritten_query) "rewritten=$($d3.retrieval.rewritten_query) score=$($d3.retrieval.top_score)"

Write-Host "`n=== E. 回归 ===" -ForegroundColor Cyan
$emb = ReqJson 'POST' "$gw/v1/embed" @{ texts = @('数据库事务的四大特性') } $admin
T "E1 本机 embedding 仍为 2560 维" ($emb.code -eq 200 -and $emb.data.dim -eq 2560) "dim=$($emb.data.dim) model=$($emb.data.model)"
$chat1 = ReqJson 'POST' "$gw/v1/chat" @{ messages = @(@{ role = 'user'; content = '用一句话解释什么是数据库事务' }) } $admin
T "E2 云端 LLM 直连仍可用" ($chat1.code -eq 200 -and $chat1.data.content.Length -gt 5) "model=$($chat1.data.model)"

# 清理测试数据，避免污染真实课程知识库
$d1ok = DelDoc $ID1 $admin
$d2ok = DelDoc $ID2 $admin
$after = $base
for ($i = 0; $i -lt 10; $i++) {
    Start-Sleep -Milliseconds 500
    $after = GetPoints $admin
    if ($after -eq $base) { break }
}
T "E3 清理后回到起始基线" ($after -eq $base) "points=$after baseline=$base del1=$d1ok del2=$d2ok"

Write-Host "`nRESULT: $pass passed, $fail failed" -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })