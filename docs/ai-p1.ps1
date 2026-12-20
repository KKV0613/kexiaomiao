# P1-1 验收：AI 服务边界
#   1) POST /v1/score 正常调用（结构化评分 json 可解析、满分范围）+ 入参校验（空串/空白/缺字段/满分越界/非数字/超长/非法 JSON）
#   2) GET /debug/net 诊断端点收敛（默认关闭 404；配置 DEBUG_ENDPOINTS_ENABLED=true 时才开放）
#   3) 真实断网注入：云端代理指向不可达端口，/v1/qa 自动降级本机 Ollama（provider=local-fallback, degraded=true）
#   4) AI 服务宕机：经网关应返回 HTTP 503 + 标准 {code:503,msg:"AI 服务暂不可用…"}，不得抛 Spring 默认错误体
# 测试先行红灯脚本：先写断言→修代码→转绿。
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File .\docs\ai-p1.ps1
$ErrorActionPreference = 'Continue'
$ws      = 'E:\大学论文\code\repo_check\kexiaomiao'
$aiDir   = Join-Path $ws 'ai'
$venvPy  = Join-Path $aiDir '.venv\Scripts\python.exe'
$logDir  = Join-Path $ws 'docs\logs'
$gwRoot  = 'http://127.0.0.1:8899/api'
$gw      = "$gwRoot/ai"
$aiBase  = 'http://127.0.0.1:8000'
$altPort = 8001
$altBase = "http://127.0.0.1:$altPort"
$CID     = 9914
$DID     = 'p1-ai-check-fallback'
$pass = 0; $fail = 0

function T([string]$name, [bool]$ok, [string]$detail = '') {
    if ($ok) { $script:pass++; Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green }
    else { $script:fail++; Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red }
}

function Http($method, $url, $body, $token, [int]$timeout = 90, $rawBody = $null) {
    $f = Join-Path $env:TEMP ("aip1-" + [guid]::NewGuid().ToString('N') + ".json")
    $o = Join-Path $env:TEMP ("aip1-" + [guid]::NewGuid().ToString('N') + ".out")
    $cargs = @('-s', '--max-time', "$timeout", '-o', $o, '-w', '%{http_code}', '-X', $method, $url)
    if ($null -ne $rawBody) {
        [IO.File]::WriteAllText($f, $rawBody, (New-Object Text.UTF8Encoding $false))
        $cargs += @('-H', 'Content-Type: application/json; charset=utf-8', '--data-binary', "@$f")
    } elseif ($null -ne $body) {
        [IO.File]::WriteAllText($f, ($body | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding $false))
        $cargs += @('-H', 'Content-Type: application/json; charset=utf-8', '--data-binary', "@$f")
    }
    if ($token) { $cargs += @('-H', "Authorization: Bearer $token") }
    $status = (& curl.exe @cargs) -join ''
    if (-not (Test-Path $o) -or -not $status) { $status = (& curl.exe @cargs) -join '' }
    $code = 0; [void][int]::TryParse(("$status").Trim(), [ref]$code)
    $text = ''
    if (Test-Path $o) { $text = [IO.File]::ReadAllText($o, [Text.Encoding]::UTF8) }
    Remove-Item -LiteralPath $f, $o -Force -ErrorAction SilentlyContinue
    $json = $null
    if ($text) { try { $json = $text | ConvertFrom-Json } catch { } }
    return [pscustomobject]@{ Status = $code; Text = $text; Json = $json }
}

function Login($u, $p) {
    $body = @{ username = $u; password = $p } | ConvertTo-Json
    $r = Invoke-RestMethod -Uri "$gwRoot/auth/login" -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 20
    return $r.data.token
}

function PidOnPort([int]$port) {
    try {
        $c = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction Stop | Select-Object -First 1
        if ($c) { return [int]$c.OwningProcess }
    } catch { }
    return 0
}

function WaitPortDown([int]$port, [int]$sec = 15) {
    $deadline = (Get-Date).AddSeconds($sec)
    while ((Get-Date) -lt $deadline) { if ((PidOnPort $port) -eq 0) { return $true }; Start-Sleep -Milliseconds 500 }
    return ((PidOnPort $port) -eq 0)
}

function WaitHealth([string]$url, [int]$sec = 60) {
    $deadline = (Get-Date).AddSeconds($sec)
    while ((Get-Date) -lt $deadline) {
        try { $h = Invoke-RestMethod $url -TimeoutSec 10; if ($h.status -eq 'UP') { return $true } } catch { }
        Start-Sleep -Milliseconds 800
    }
    return $false
}

function KillPort([int]$port) {
    $p = PidOnPort $port
    if ($p -gt 0) { & taskkill.exe /PID $p /T /F 2>$null | Out-Null }
}

function StartMainAi() {
    $out = Join-Path $logDir 'kxm-ai.log'; $err = Join-Path $logDir 'kxm-ai.log.err'
    Start-Process -FilePath $venvPy -ArgumentList @('-m', 'uvicorn', 'app.main:app', '--host', '127.0.0.1', '--port', '8000') `
        -WorkingDirectory $aiDir -WindowStyle Hidden -RedirectStandardOutput $out -RedirectStandardError $err | Out-Null
}

$admin   = Login 'admin' 'admin123'
$teacher = Login 'teacher' 'teacher123'
$student = Login 'student' 'student123'
Write-Host "登录 token: admin=$([bool]$admin) teacher=$([bool]$teacher) student=$([bool]$student)" -ForegroundColor DarkGray

try {
    Write-Host "`n=== A. /v1/score 正常调用（结构化评分） ===" -ForegroundColor Cyan
    $scoreBody = @{
        question = '简述数据库事务的 ACID 四个特性。'
        reference_answer = '原子性、一致性、隔离性、持久性。原子性指事务要么全部完成要么全部不做；一致性指事务前后数据一致；隔离性指并发事务互不干扰；持久性指提交后修改永久生效。'
        student_answer = 'ACID 是原子性、一致性、隔离性、持久性。原子性保证操作全做或全不做，一致性保证数据前后一致，隔离性让并发事务互不干扰，持久性保证提交后不会丢失。'
        total_score = 10
    }
    $r = Http 'POST' "$gw/v1/score" $scoreBody $teacher 120
    $d = $r.Json.data
    T 'A1 教师调用 /v1/score 返回 200 且有 raw/provider/model/human_review_required' `
        ($r.Status -eq 200 -and $r.Json.code -eq 200 -and $d.raw -and $d.provider -and $d.model -and $d.human_review_required -eq $true) `
        "http=$($r.Status) code=$($r.Json.code) provider=$($d.provider) model=$($d.model)"
    $hasScore = ($null -ne $d.score) -and ($d.score -is [ValueType] -or "$($d.score)" -match '^\d+(\.\d+)?$')
    T 'A2 返回已结构化的 score 字段（数值，不是只有 raw 字符串）' `
        ($r.Json.code -eq 200 -and $hasScore -and [double]$d.score -ge 0 -and [double]$d.score -le 10) `
        "score=$($d.score) type=$(if ($null -ne $d.score) { $d.score.GetType().Name } else { 'null' })"
    $dimOk = $false
    if ($d.dimensions) {
        $names = @($d.dimensions.PSObject.Properties.Name)
        $dimOk = ($names -contains '知识准确') -and ($names -contains '逻辑完整') -and ($names -contains '表达规范')
    }
    T 'A3 dimensions 包含 知识准确/逻辑完整/表达规范 三个维度' $dimOk ("dimensions=" + (($d.dimensions.PSObject.Properties.Name) -join ','))
    T 'A4 comment 与 suggestion 非空' ([bool]$d.comment -and [bool]$d.suggestion) "comment=$("$($d.comment)".Substring(0,[Math]::Min(24,"$($d.comment)".Length)))…"

    $scoreLow = @{
        question = '简述数据库事务的 ACID 四个特性。'
        reference_answer = '原子性、一致性、隔离性、持久性，并分别解释。'
        student_answer = '不知道，不会。'
        total_score = 10
    }
    $r2 = Http 'POST' "$gw/v1/score" $scoreLow $teacher 120
    $lowOk = ($r2.Json.code -eq 200) -and ($null -ne $r2.Json.data.score) -and ([double]$r2.Json.data.score -le 5)
    T 'A5 答「不知道」得分应 <= 满分一半（不能乱给高分）' $lowOk "score=$($r2.Json.data.score) code=$($r2.Json.code)"

    Write-Host "`n=== B. /v1/score 入参校验（应 422 且 {code:422,msg}） ===" -ForegroundColor Cyan
    $base = @{ question = 'q'; reference_answer = 'r'; student_answer = 's'; total_score = 10 }
    function NewBody($over) { $h = @{}; foreach ($k in $base.Keys) { $h[$k] = $base[$k] }; foreach ($k in $over.Keys) { $h[$k] = $over[$k] }; if ($over.ContainsKey('__remove')) { $h.Remove($over['__remove']) }; return $h }

    $b1 = Http 'POST' "$gw/v1/score" (NewBody @{ student_answer = '' }) $teacher 20
    T 'B1 空字符串学生答案 => 422' ($b1.Status -eq 422 -and $b1.Json.code -eq 422) "http=$($b1.Status) code=$($b1.Json.code) msg=$($b1.Json.msg)"
    $b2 = Http 'POST' "$gw/v1/score" (NewBody @{ student_answer = '   ' }) $teacher 20
    T 'B2 纯空白学生答案 => 422' ($b2.Status -eq 422 -and $b2.Json.code -eq 422) "http=$($b2.Status) code=$($b2.Json.code) msg=$($b2.Json.msg)"
    $h3 = @{ question = 'q'; reference_answer = 'r'; total_score = 10 }
    $b3 = Http 'POST' "$gw/v1/score" $h3 $teacher 20
    T 'B3 缺 student_answer 字段 => 422' ($b3.Status -eq 422 -and $b3.Json.code -eq 422) "http=$($b3.Status) code=$($b3.Json.code) msg=$($b3.Json.msg)"
    $h4 = @{ student_answer = 's'; reference_answer = 'r'; total_score = 10 }
    $b4 = Http 'POST' "$gw/v1/score" $h4 $teacher 20
    T 'B4 缺 question 字段 => 422' ($b4.Status -eq 422 -and $b4.Json.code -eq 422) "http=$($b4.Status) code=$($b4.Json.code) msg=$($b4.Json.msg)"
    $b5 = Http 'POST' "$gw/v1/score" (NewBody @{ question = '   ' }) $teacher 20
    T 'B5 纯空白 question => 422' ($b5.Status -eq 422 -and $b5.Json.code -eq 422) "http=$($b5.Status) code=$($b5.Json.code) msg=$($b5.Json.msg)"
    $b6 = Http 'POST' "$gw/v1/score" (NewBody @{ total_score = 0 }) $teacher 20
    T 'B6 total_score=0 => 422' ($b6.Status -eq 422 -and $b6.Json.code -eq 422) "http=$($b6.Status) code=$($b6.Json.code) msg=$($b6.Json.msg)"
    $b7 = Http 'POST' "$gw/v1/score" (NewBody @{ total_score = -5 }) $teacher 20
    T 'B7 total_score=-5 => 422' ($b7.Status -eq 422 -and $b7.Json.code -eq 422) "http=$($b7.Status) code=$($b7.Json.code) msg=$($b7.Json.msg)"
    $b8 = Http 'POST' "$gw/v1/score" (NewBody @{ total_score = 101 }) $teacher 20
    T 'B8 total_score=101（越上界）=> 422' ($b8.Status -eq 422 -and $b8.Json.code -eq 422) "http=$($b8.Status) code=$($b8.Json.code) msg=$($b8.Json.msg)"
    $b9 = Http 'POST' "$gw/v1/score" (NewBody @{ total_score = 'abc' }) $teacher 20
    T 'B9 total_score="abc" => 422' ($b9.Status -eq 422 -and $b9.Json.code -eq 422) "http=$($b9.Status) code=$($b9.Json.code) msg=$($b9.Json.msg)"
    $bigQ = 'x' * 2500
    $b10 = Http 'POST' "$gw/v1/score" (NewBody @{ question = $bigQ }) $teacher 20
    T 'B10 question 超过 2000 字 => 422' ($b10.Status -eq 422 -and $b10.Json.code -eq 422) "http=$($b10.Status) code=$($b10.Json.code) msg=$($b10.Json.msg)"
    $b11 = Http 'POST' "$gw/v1/score" $null $teacher 20 -rawBody '{"question": "q", "reference_answer": "r", "student_answer": "s", '
    T 'B11 非法 JSON 体 => 422' ($b11.Status -eq 422 -and $b11.Json.code -eq 422) "http=$($b11.Status) code=$($b11.Json.code) msg=$($b11.Json.msg)"

    Write-Host "`n=== C. 权限 + /debug/net 收敛 ===" -ForegroundColor Cyan
    $c0 = Http 'POST' "$gw/v1/score" @{ question = 'q' } $admin 20
    T 'C0 admin 也可调用 /v1/score（缺字段 422，未被网关 403 拦）' ($c0.Status -eq 422) "http=$($c0.Status) code=$($c0.Json.code)"
    $c1 = Http 'POST' "$gw/v1/score" $scoreBody $student 20
    T 'C1 student 调 /v1/score => 网关 403' ($c1.Status -eq 403 -and $c1.Json.code -eq 403) "http=$($c1.Status) code=$($c1.Json.code) msg=$($c1.Json.msg)"
    $c2 = Http 'GET' "$gw/v1/score" $null $null 20
    T 'C2 无 token 调 /v1/score => 网关 401' ($c2.Status -eq 401 -and $c2.Json.code -eq 401) "http=$($c2.Status) code=$($c2.Json.code) msg=$($c2.Json.msg)"
    $c3 = Http 'GET' "$aiBase/debug/net" $null $null 20
    T 'C3 诊断端点 /debug/net 默认关闭（直连 AI 应 404，不得暴露环境变量和 Qdrant 探测）' ($c3.Status -eq 404 -and $c3.Json.code -eq 404) "http=$($c3.Status) code=$($c3.Json.code) body=$($c3.Text.Substring(0,[Math]::Min(60,$c3.Text.Length)))"
    $c4 = Http 'GET' "$gw/debug/net" $null $admin 20
    T 'C4 诊断端点经网关带 admin 也应 404（默认关闭）' ($c4.Status -eq 404 -and $c4.Json.code -eq 404) "http=$($c4.Status) code=$($c4.Json.code)"
    $c5 = Http 'GET' "$gw/debug/net" $null $null 20
    T 'C5 诊断端点经网关无 token => 401（网关先鉴权）' ($c5.Status -eq 401 -and $c5.Json.code -eq 401) "http=$($c5.Status) code=$($c5.Json.code)"

    Write-Host "`n=== D. 真实断网注入：云端不可达 → /v1/qa 降级本机 Ollama ===" -ForegroundColor Cyan
    # 造一份测试课件（走主实例索引）
    $docText = "数据库事务是指作为单个逻辑工作单元执行的一系列操作。事务具有四个特性：原子性、一致性、隔离性、持久性，简称 ACID。`n" +
               "原子性指事务中的操作要么全部完成，要么全部不做；一致性指事务前后数据保持一致；隔离性指并发事务互不干扰；持久性指提交后修改永久有效。"
    $ix = Http 'POST' "$gw/v1/index" @{ doc_id = $DID; course_id = $CID; title = '事务 ACID'; text = $docText } $admin 60
    T 'D1 主实例写入测试课件成功' ($ix.Json.code -eq 200 -and $ix.Json.data.chunks -ge 1) "chunks=$($ix.Json.data.chunks)"

    # 基线：主实例（cloud 正常）provider=cloud，非降级
    $qaCloud = Http 'POST' "$gw/v1/qa" @{ question = '数据库事务的 ACID 四个特性是什么'; course_id = $CID } $admin 120
    T "D0 主实例正常走云端（provider=cloud，非降级，未拒答）" ($qaCloud.Json.code -eq 200 -and $qaCloud.Json.data.provider -eq 'cloud' -and $qaCloud.Json.data.degraded -ne $true -and $qaCloud.Json.data.retrieval.refused -eq $false) `
        "code=$($qaCloud.Json.code) provider=$($qaCloud.Json.data.provider) degraded=$($qaCloud.Json.data.degraded) refused=$($qaCloud.Json.data.retrieval.refused)"

    # 起 8001 备用实例：云端口代理指向本机 9 端口（连接拒绝=真实网络不可达），并开启 debug 开关验证开关生效
    # P1-6 加固：隐藏窗口 + 高负载下 Python 启动可能很慢或偶发早退，最多尝试 2 次，每次等待 120s，进程早退立即重试
    $oldProxy = $env:LLM_PROXY; $oldProv = $env:LLM_PROVIDER; $oldFb = $env:LLM_FALLBACK_LOCAL; $oldDbg = $env:DEBUG_ENDPOINTS_ENABLED
    $altOut = Join-Path $logDir 'kxm-ai-alt-8001.log'; $altErr = Join-Path $logDir 'kxm-ai-alt-8001.log.err'
    $altProc = $null
    $up = $false
    $altNote = ''
    for ($attempt = 1; $attempt -le 2 -and -not $up; $attempt++) {
        KillPort $altPort | Out-Null
        $env:LLM_PROXY = 'http://127.0.0.1:9'; $env:LLM_PROVIDER = 'cloud'; $env:LLM_FALLBACK_LOCAL = 'true'; $env:DEBUG_ENDPOINTS_ENABLED = 'true'
        try {
            $altProc = Start-Process -FilePath $venvPy -ArgumentList @('-m', 'uvicorn', 'app.main:app', '--host', '127.0.0.1', '--port', "$altPort") `
                -WorkingDirectory $aiDir -WindowStyle Hidden -RedirectStandardOutput $altOut -RedirectStandardError $altErr -PassThru
            $null = $altProc.Handle
        } finally {
            $env:LLM_PROXY = $oldProxy; $env:LLM_PROVIDER = $oldProv; $env:LLM_FALLBACK_LOCAL = $oldFb; $env:DEBUG_ENDPOINTS_ENABLED = $oldDbg
        }
        $altDeadline = (Get-Date).AddSeconds(120)
        while ((Get-Date) -lt $altDeadline) {
            try { $altProc.Refresh() } catch { }
            if ($altProc.HasExited) { break }
            try { $h = Invoke-RestMethod "$altBase/health" -TimeoutSec 5; if ($h.status -eq 'UP') { $up = $true; break } } catch { }
            Start-Sleep -Milliseconds 800
        }
        if (-not $up) {
            $ec = if ($altProc.HasExited) { $altProc.ExitCode } else { 'running' }
            $altNote += " attempt$attempt(pid=$($altProc.Id),exit=$ec)"
            if ($altProc -and -not $altProc.HasExited) { Stop-Process -Id $altProc.Id -Force -ErrorAction SilentlyContinue }
            KillPort $altPort | Out-Null
            if ($attempt -lt 2) { Start-Sleep -Seconds 2 }
        }
    }
    T 'D2 断网备用实例(8001)已就绪' $up ("pid=" + $(if ($altProc) { $altProc.Id } else { 'n/a' }) + " up=$up$altNote")

    $c6 = Http 'GET' "$altBase/debug/net" $null $null 20
    T 'D3 开关 DEBUG_ENDPOINTS_ENABLED=true 时 /debug/net 可访问（开关有效）' ($c6.Status -eq 200 -and $c6.Json.target) "http=$($c6.Status)"

    $qaLocal = Http 'POST' "$altBase/v1/qa" @{ question = '数据库事务的 ACID 四个特性是什么'; course_id = $CID } $null 260
    $qd = $qaLocal.Json.data
    $ansLen = if ($qd -and $qd.answer) { $qd.answer.Length } else { 0 }
    T 'D4 断网时 /v1/qa 仍返回 200（服务不整体挂）' ($qaLocal.Status -eq 200 -and $qaLocal.Json.code -eq 200) "http=$($qaLocal.Status) code=$($qaLocal.Json.code) msg=$($qaLocal.Json.msg)"
    T 'D5 降级到本机：provider=local-fallback、model=qwen3:4b' ($qd -and $qd.provider -eq 'local-fallback' -and $qd.model -eq 'qwen3:4b') "provider=$($qd.provider) model=$($qd.model)"
    T 'D6 响应标记 degraded=true' ($qd -and $qd.degraded -eq $true) "degraded=$($qd.degraded)"
    T 'D7 降级答案真实有内容（非 mock、非拒答）且带引用' ($ansLen -gt 20 -and ($qd.answer -notmatch 'mock 模式') -and $qd.retrieval.refused -eq $false -and $qd.citations.Count -ge 1) "len=$ansLen refused=$($qd.retrieval.refused) citations=$($qd.citations.Count)"

    $qaErr = Http 'POST' "$altBase/v1/qa" @{ question = '   '; course_id = $CID } $null 20
    T 'D8 断网实例空白 question => 400' ($qaErr.Json.code -eq 400) "code=$($qaErr.Json.code) msg=$($qaErr.Json.msg)"

    # 停掉 8001
    if ($altProc -and -not $altProc.HasExited) { Stop-Process -Id $altProc.Id -Force -ErrorAction SilentlyContinue }
    KillPort $altPort
    $downAlt = WaitPortDown $altPort 15
    T 'D9 备用实例已清理（端口释放）' $downAlt "port=$altPort"
    $del = Http 'DELETE' "$gw/v1/index/$DID" $null $admin 30
    T 'D10 测试课件已删除' ($del.Json.code -eq 200) "code=$($del.Json.code)"

    Write-Host "`n=== E. AI 服务宕机：网关应返回标准 503 ===" -ForegroundColor Cyan
    KillPort 8000
    $down8000 = WaitPortDown 8000 15
    T 'E0 主 AI 实例(8000)已停止' $down8000
    $e1 = Http 'POST' "$gw/v1/score" $scoreBody $teacher 30
    T 'E1 AI 宕机时 /v1/score => HTTP 503 + {code:503, msg 含 "AI 服务暂不可用"}' `
        ($e1.Status -eq 503 -and $e1.Json.code -eq 503 -and $e1.Json.msg -match 'AI 服务暂不可用') `
        "http=$($e1.Status) code=$($e1.Json.code) msg=$($e1.Json.msg) text=$($e1.Text.Substring(0,[Math]::Min(80,$e1.Text.Length)))"
    $e2 = Http 'POST' "$gw/v1/qa" @{ question = '你好'; course_id = 9911 } $admin 30
    T 'E2 AI 宕机时 /v1/qa => HTTP 503 + 标准业务错误体' ($e2.Status -eq 503 -and $e2.Json.code -eq 503 -and $e2.Json.msg -match 'AI 服务') `
        "http=$($e2.Status) code=$($e2.Json.code) msg=$($e2.Json.msg)"
    $e3 = Http 'GET' "$gw/health" $null $null 30
    T 'E3 AI 宕机时 /api/ai/health 经网关也不得返回 Spring 默认堆栈体' ($e3.Status -eq 503 -and $e3.Text -notmatch 'Exception|java\.lang|at com\.|Whitelabel') `
        "http=$($e3.Status) len=$($e3.Text.Length) text=$($e3.Text.Substring(0,[Math]::Min(60,$e3.Text.Length)))"
    $e4 = Http 'POST' "$gw/v1/score" $scoreBody $teacher 30
    T 'E4 网关错误体统一含 code/msg/data 三字段' ($e4.Json -and $null -ne $e4.Json.code -and $null -ne $e4.Json.msg -and $e4.Json.PSObject.Properties.Name -contains 'data') "keys=$(($e4.Json.PSObject.Properties.Name) -join ',')"

    StartMainAi
    $up8000 = WaitHealth "$aiBase/health" 90
    T 'E5 主 AI 实例重新拉起并恢复健康' $up8000
    $e6 = Http 'GET' "$gw/health" $null $null 20
    T 'E6 恢复后经网关 /api/ai/health 正常 200' ($e6.Status -eq 200 -and $e6.Json.status -eq 'UP') "http=$($e6.Status)"
} finally {
    # 兜底清理：8001 / 测试课件 / 8000 保活
    if ($altProc -and -not $altProc.HasExited) { Stop-Process -Id $altProc.Id -Force -ErrorAction SilentlyContinue }
    KillPort $altPort
    if ((PidOnPort 8000) -eq 0) { StartMainAi | Out-Null; WaitHealth "$aiBase/health" 90 | Out-Null }
    try { $null = Invoke-RestMethod -Uri "$gw/v1/index/$DID" -Method Delete -Headers @{ Authorization = "Bearer $admin" } -TimeoutSec 15 } catch { }
}

Write-Host "`n===== P1-1 AI 边界: PASS=$pass FAIL=$fail =====" -ForegroundColor Yellow
if ($fail -gt 0) { exit 1 }