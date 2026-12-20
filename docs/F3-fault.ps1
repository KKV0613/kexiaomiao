# F3 容灾验收：把依赖依次打挂（AI 服务 / Qdrant / Ollama），验证降级与恢复，最后全部拉起
# 用法：powershell -ExecutionPolicy Bypass -File .\docs\F3-fault.ps1
# 说明：脚本每段都自带恢复；若中途失败，可手动跑 .\docs\start-all.ps1 恢复全部服务。
$ErrorActionPreference = 'Continue'
$gw = 'http://127.0.0.1:8899/api/ai'
$root = Split-Path $PSScriptRoot -Parent
$aiDir = Join-Path $root 'ai'
$venvPy = Join-Path $aiDir '.venv\Scripts\python.exe'
$logDir = Join-Path $PSScriptRoot 'logs'
$ollamaExe = Join-Path $env:LOCALAPPDATA 'Programs\Ollama\ollama.exe'
$pass = 0; $fail = 0

function T($name, $cond, $detail) {
    if ($cond) { $script:pass++; Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green }
    else { $script:fail++; Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red }
}

function Login($u, $p) {
    $body = @{ username = $u; password = $p } | ConvertTo-Json
    $r = Invoke-RestMethod -Uri 'http://127.0.0.1:8899/api/auth/login' -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 20
    return $r.data.token
}

function HttpCall($method, $url, $jsonText, $token, $timeoutSec = 20) {
    $f = Join-Path $env:TEMP ("f3f-" + [guid]::NewGuid().ToString('N') + ".json")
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
    if (Test-Path $o) { try { $raw = [IO.File]::ReadAllText($o, [Text.Encoding]::UTF8) } catch { } }
    Remove-Item -LiteralPath $f, $o -Force -ErrorAction SilentlyContinue
    $j = $null
    if ($raw) { try { $j = $raw | ConvertFrom-Json } catch { } }
    return [pscustomobject]@{ http = [int]$code; json = $j; raw = $raw; ms = [int]$sw.ElapsedMilliseconds }
}

function PostJ($path, $obj, $token, $timeoutSec = 20) {
    return (HttpCall 'POST' "$gw$path" ($obj | ConvertTo-Json -Depth 8) $token $timeoutSec)
}

function Start-Detached($file, $argList, $workDir, $outLog, $errLog) {
    $quoted = ($argList | ForEach-Object { "'" + ($_ -replace "'", "''") + "'" }) -join ','
    $inner = "Start-Process -FilePath '{0}' -ArgumentList @({1}) -RedirectStandardOutput '{2}' -RedirectStandardError '{3}' -WindowStyle Hidden" -f $file, $quoted, $outLog, $errLog
    if ($workDir) { $inner += " -WorkingDirectory '$workDir'" }
    return (Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = "powershell.exe -NoProfile -WindowStyle Hidden -Command `"$inner`"" })
}

function Wait-Url($url, $sec) {
    $dl = (Get-Date).AddSeconds($sec)
    while ((Get-Date) -lt $dl) {
        try { $null = Invoke-RestMethod $url -TimeoutSec 10; return $true } catch { Start-Sleep -Milliseconds 1500 }
    }
    return $false
}

function Wait-UrlDown($url, $sec) {
    $dl = (Get-Date).AddSeconds($sec)
    while ((Get-Date) -lt $dl) {
        try { $null = Invoke-RestMethod $url -TimeoutSec 2 } catch { return $true }
        Start-Sleep -Milliseconds 500
    }
    return $false
}

function Kill-Port($port) {
    $c = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { Stop-Process -Id $c.OwningProcess -Force -ErrorAction SilentlyContinue; return $c.OwningProcess }
    return $null
}

function Start-Ai() {
    # 坑：经 Win32_Process 起一个外层 powershell 再 Start-Process，外层退出时子进程有时会被收走，
    # 导致「AI 重启后恢复」这一步偶发失败，后面所有依赖 AI 的用例连带 503。
    # 直接从当前进程 Start-Process 拉起最稳；再加一次重试与更长等待（本机跑 embedding 时冷启动慢）。
    for ($k = 0; $k -lt 2; $k++) {
        try {
            Start-Process -FilePath $venvPy `
                -ArgumentList @('-m', 'uvicorn', 'app.main:app', '--host', '127.0.0.1', '--port', '8000') `
                -WorkingDirectory $aiDir `
                -RedirectStandardOutput (Join-Path $logDir 'kxm-ai.log') `
                -RedirectStandardError (Join-Path $logDir 'kxm-ai.log.err') `
                -WindowStyle Hidden
        } catch { }
        if (Wait-Url 'http://127.0.0.1:8000/health' 120) { return $true }
        Kill-Port 8000 | Out-Null
        Start-Sleep -Seconds 2
    }
    return $false
}

function SshVm($cmd) { & ssh -i "$env:USERPROFILE\.ssh\id_rsa" -o ConnectTimeout=10 -o StrictHostKeyChecking=no root@192.168.100.128 $cmd 2>&1 | Out-String }

$admin = Login 'admin' 'admin123'
$base = [int]((Invoke-RestMethod "http://127.0.0.1:8000/health" -TimeoutSec 10).kb_points)
$r0 = PostJ '/v1/rag/search' @{ query = '数据库事务'; course_id = 9931; k = 3 } $admin
T "0 初始状态正常" ($r0.http -eq 200 -and $r0.json.code -eq 200) "http=$($r0.http) code=$($r0.json.code) base_points=$base"

Write-Host "`n=== A. AI 服务进程宕机 ===" -ForegroundColor Cyan
Kill-Port 8000 | Out-Null
Start-Sleep -Milliseconds 800
$a1 = PostJ '/v1/rag/search' @{ query = '事务'; course_id = 9931; k = 3 } $admin 20
T "A1 AI 宕机时网关快速报错（不挂死）" (($a1.http -in 500,502,503,504) -and $a1.ms -lt 15000) "http=$($a1.http) ms=$($a1.ms) body=$($a1.raw.Substring(0,[Math]::Min(80,$a1.raw.Length)))"
$a2 = HttpCall 'GET' "$gw/health" $null $admin 15
T "A2 AI 宕机时 /health 不可用（非 200）" ($a2.http -ne 200) "http=$($a2.http) ms=$($a2.ms)"
$up = Start-Ai
T "A3 AI 重启后恢复" ($up) "health_up=$up"
$a3 = PostJ '/v1/rag/search' @{ query = '事务'; course_id = 9931; k = 3 } $admin 30
T "A4 AI 恢复后检索正常" ($a3.http -eq 200 -and $a3.json.code -eq 200) "http=$($a3.http) code=$($a3.json.code)"

Write-Host "`n=== B. Qdrant 宕机（VM docker stop kxm-qdrant） ===" -ForegroundColor Cyan
SshVm 'docker stop kxm-qdrant' | Out-Null
$qdown = Wait-UrlDown 'http://192.168.100.128:6333/collections' 20
T "B0 Qdrant 已停" ($qdown) "down=$qdown"
$h = HttpCall 'GET' "$gw/health" $null $admin 30
T "B1 Qdrant 宕机时 /health 仍 200 UP，kb_points=unreachable" ($h.http -eq 200 -and $h.json.status -eq 'UP' -and $h.json.kb_points -eq 'unreachable') "http=$($h.http) status=$($h.json.status) kb_points=$($h.json.kb_points) ms=$($h.ms)"
$b2 = PostJ '/v1/rag/search' @{ query = '事务'; course_id = 9931; k = 3 } $admin 60
T "B2 Qdrant 宕机时检索返回业务错误（不 500 裸奔、进程不挂）" ($b2.http -eq 200 -and $b2.json.code -eq 500 -and $b2.json.msg -match '检索失败') "code=$($b2.json.code) msg=$($b2.json.msg.Substring(0,[Math]::Min(60,$b2.json.msg.Length)))"
$b3 = PostJ '/v1/qa' @{ question = '数据库事务的 ACID 是什么'; course_id = 9931 } $admin 60
T "B3 Qdrant 宕机时问答返回业务错误" ($b3.http -eq 200 -and $b3.json.code -eq 500) "code=$($b3.json.code) msg=$($b3.json.msg.Substring(0,[Math]::Min(50,$b3.json.msg.Length)))"
SshVm 'docker start kxm-qdrant' | Out-Null
$qup = Wait-Url 'http://192.168.100.128:6333/collections' 40
T "B4 Qdrant 已拉起" ($qup) "up=$qup"
Start-Sleep -Seconds 2
$h2 = HttpCall 'GET' "$gw/health" $null $admin 30
T "B5 Qdrant 恢复后 health 点数可读" ($h2.http -eq 200 -and $h2.json.kb_points -ne 'unreachable') "kb_points=$($h2.json.kb_points)"
$b5 = PostJ '/v1/rag/search' @{ query = '事务'; course_id = 9931; k = 3 } $admin 60
T "B6 Qdrant 恢复后检索正常" ($b5.http -eq 200 -and $b5.json.code -eq 200) "http=$($b5.http) code=$($b5.json.code)"

Write-Host "`n=== C. Ollama 宕机（本地 embedding / 降级模型依赖） ===" -ForegroundColor Cyan
Kill-Port 11434 | Out-Null
# 托盘进程 'ollama app' 会把 serve 重新拉起来，要一起结束才能真正模拟 Ollama 宕机
Get-Process -Name 'ollama','ollama app' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
$odown = Wait-UrlDown 'http://127.0.0.1:11434/api/tags' 15
T "C0 Ollama 已停" ($odown) "down=$odown"
$c1 = PostJ '/v1/embed' @{ texts = @('数据库事务') } $admin 60
T "C1 Ollama 宕机时 /v1/embed 返回业务错误" ($c1.http -eq 200 -and $c1.json.code -eq 500 -and [bool]$c1.json.msg) "code=$($c1.json.code) msg=$($c1.json.msg.Substring(0,[Math]::Min(60,$c1.json.msg.Length)))"
$c2 = PostJ '/v1/rag/search' @{ query = '数据库事务'; course_id = 9931; k = 3 } $admin 60
T "C2 Ollama 宕机时检索返回业务错误（embed 失败被兜住）" ($c2.http -eq 200 -and $c2.json.code -eq 500) "code=$($c2.json.code) msg=$($c2.json.msg.Substring(0,[Math]::Min(50,$c2.json.msg.Length)))"
$c3 = HttpCall 'GET' "$gw/health" $null $admin 20
T "C3 Ollama 宕机时 /health 仍 200 UP（不依赖 Ollama）" ($c3.http -eq 200 -and $c3.json.status -eq 'UP') "http=$($c3.http) status=$($c3.json.status)"
Start-Detached $ollamaExe @('serve') $null (Join-Path $logDir 'ollama.log') (Join-Path $logDir 'ollama.log.err') | Out-Null
$oup = Wait-Url 'http://127.0.0.1:11434/api/tags' 60
T "C4 Ollama 已拉起" ($oup) "up=$oup"
$c4 = PostJ '/v1/embed' @{ texts = @('数据库事务') } $admin 90
T "C5 Ollama 恢复后 embedding 正常（2560 维）" ($c4.http -eq 200 -and $c4.json.code -eq 200 -and $c4.json.data.dim -eq 2560) "dim=$($c4.json.data.dim)"
$c5 = PostJ '/v1/rag/search' @{ query = '数据库事务'; course_id = 9931; k = 3 } $admin 60
T "C6 Ollama 恢复后检索正常" ($c5.http -eq 200 -and $c5.json.code -eq 200) "http=$($c5.http) code=$($c5.json.code)"

Write-Host "`n=== D. 收尾：全部恢复确认 ===" -ForegroundColor Cyan
$end = [int]((Invoke-RestMethod "http://127.0.0.1:8000/health" -TimeoutSec 10).kb_points)
T "D1 全部恢复后点数与基线一致（无脏数据）" ($end -eq $base) "points=$end base=$base"
$d2 = PostJ '/v1/qa' @{ question = '今天午饭吃什么'; course_id = 9931 } $admin 60
T "D2 全部恢复后问答链路正常（无关问题拒答）" ($d2.http -eq 200 -and $d2.json.code -eq 200 -and $d2.json.data.retrieval.refused -eq $true) "code=$($d2.json.code) refused=$($d2.json.data.retrieval.refused)"

Write-Host "`nRESULT: $pass passed, $fail failed" -ForegroundColor Cyan