# 课小喵 · 启动与自检脚本（Windows / PowerShell）
# 用法：
#   .\docs\start-all.ps1          # 后台启动 7 个 Java 服务 + AI + 前端 Vite，并按健康检查等待
#   .\docs\smoke.ps1              # 跑 15 项自检
#   .\docs\stop-all.ps1           # 停止全部

$ErrorActionPreference = 'Stop'

$root      = Split-Path $PSScriptRoot -Parent
$backend   = Join-Path $root 'backend'
$aiDir     = Join-Path $root 'ai'
$webDir    = Join-Path $root 'web'
$logDir    = Join-Path $PSScriptRoot 'logs'
$javaHome  = 'C:\Program Files\Java\jdk-21.0.11'
$java      = Join-Path $javaHome 'bin\java.exe'
$venvPy    = Join-Path $aiDir '.venv\Scripts\python.exe'
$ollamaExe = Join-Path $env:LOCALAPPDATA 'Programs\Ollama\ollama.exe'

if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir | Out-Null }

# 启动一个「独立控制台」的后台进程。
# 教训（2026-12-16）：早先用 cmd.exe 直接把 java 挂在当前控制台上（Win32_Process.Create cmd /c java ...），
# 工具命令超时被强杀 / 环境重连发 Ctrl+C 时，信号会顺着控制台传给全部服务，日志只剩一行 ^C、服务全死。
# 改成 WMI 拉起一个隐藏的 powershell 再 Start-Process -WindowStyle Hidden：子进程有自己的控制台，
# 与调用方彻底脱钩。注意各路径不要带空格（本机工程路径无空格）。
function Start-Detached($file, $argList, $workDir, $outLog, $errLog) {
    $quoted = ($argList | ForEach-Object { "'" + ($_ -replace "'", "''") + "'" }) -join ','
    $inner = "Start-Process -FilePath '{0}' -ArgumentList @({1}) -RedirectStandardOutput '{2}' -RedirectStandardError '{3}' -WindowStyle Hidden" -f $file, $quoted, $outLog, $errLog
    if ($workDir) { $inner += " -WorkingDirectory '$workDir'" }
    $cmd = "powershell.exe -NoProfile -WindowStyle Hidden -Command `"$inner`""
    return (Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = $cmd })
}

function Start-Svc($name, $jarPath, $port) {
    $jar = Join-Path $backend "$name\target\$name-1.0.0.jar"
    if (-not (Test-Path $jar)) { Write-Host "[SKIP] $name jar 不存在，请先 mvn -DskipTests install" -ForegroundColor Yellow; return $false }
    $log = Join-Path $logDir "$name.log"
    $res = Start-Detached $java @('-Xms256m', '-Xmx512m', '-Dfile.encoding=UTF-8', '-jar', $jar) $null $log "$log.err"
    if ($res.ReturnValue -ne 0) { Write-Host "[FAIL] $name 启动失败 rc=$($res.ReturnValue)" -ForegroundColor Red; return $false }
    Write-Host "[START] $name (launcher pid=$($res.ProcessId)) -> :$port  (log: $log)" -ForegroundColor Green
    return $true
}

# 固定睡眠不可靠：Windows 上同时拉起多个 JVM 会偶发 "Failed to start thread (EACCES)"，
# 而且 gateway 冷启动实测要 50 秒。改成"边起边等健康检查"，谁慢等谁；等不到就重起一次。
function Wait-Health($name, $port, $timeoutSec = 120) {
    $deadline = (Get-Date).AddSeconds($timeoutSec)
    while ((Get-Date) -lt $deadline) {
        try {
            $r = Invoke-RestMethod "http://127.0.0.1:$port/actuator/health" -TimeoutSec 3
            if ($r.status -eq 'UP') { Write-Host ("[UP]    {0} :{1}" -f $name, $port) -ForegroundColor Green; return $true }
        } catch { }
        Start-Sleep -Milliseconds 1500
    }
    Write-Host ("[TIMEOUT] {0} :{1} 未在 {2}s 内 UP，查日志 {3}" -f $name, $port, $timeoutSec, (Join-Path $logDir "$name.log")) -ForegroundColor Red
    return $false
}

function Start-Ensure($name, $port, $timeoutSec = 120) {
    if (-not (Start-Svc $name $null $port)) { return }
    if (Wait-Health $name $port $timeoutSec) { return }
    Write-Host "[RETRY] $name 未就绪，重起一次..." -ForegroundColor Yellow
    Start-Svc $name $null $port | Out-Null
    Wait-Health $name $port $timeoutSec | Out-Null
}

# ---- 0. 本地 Ollama（embedding / 降级 LLM 依赖它，没起就拉起来）----
$ollamaUp = $false
try { $null = Invoke-RestMethod "http://127.0.0.1:11434/api/tags" -TimeoutSec 3; $ollamaUp = $true } catch { }
if (-not $ollamaUp -and (Test-Path $ollamaExe)) {
    $ores = Start-Detached $ollamaExe @('serve') $null (Join-Path $logDir 'ollama.log') (Join-Path $logDir 'ollama.log.err')
    if ($ores.ReturnValue -eq 0) { Write-Host "[START] ollama serve (launcher pid=$($ores.ProcessId)) -> :11434" -ForegroundColor Green }
    $dl = (Get-Date).AddSeconds(40)
    while ((Get-Date) -lt $dl) {
        try { $null = Invoke-RestMethod "http://127.0.0.1:11434/api/tags" -TimeoutSec 3; $ollamaUp = $true; break } catch { Start-Sleep -Milliseconds 1500 }
    }
}
if ($ollamaUp) { Write-Host "[UP]    ollama :11434" -ForegroundColor Green } else { Write-Host "[WARN] ollama 未就绪，AI embed 会失败" -ForegroundColor Yellow }

Write-Host "=== 启动顺序：auth -> system -> course -> question -> exam -> score -> gateway -> ai -> web ===" -ForegroundColor Cyan

Start-Ensure 'kxm-auth'     9001
Start-Ensure 'kxm-system'   9002
Start-Ensure 'kxm-course'   9003
Start-Ensure 'kxm-question' 9005
Start-Ensure 'kxm-exam'     9004
Start-Ensure 'kxm-score'    9006
Start-Ensure 'kxm-gateway'  8899 180

if (Test-Path $venvPy) {
    $aiLog = Join-Path $logDir 'kxm-ai.log'
    $aiRes = Start-Detached $venvPy @('-m', 'uvicorn', 'app.main:app', '--host', '127.0.0.1', '--port', '8000') $aiDir $aiLog "$aiLog.err"
    if ($aiRes.ReturnValue -eq 0) {
        Write-Host "[START] kxm-ai (launcher pid=$($aiRes.ProcessId)) -> :8000 (log: $aiLog)" -ForegroundColor Green
        $dl = (Get-Date).AddSeconds(40)
        while ((Get-Date) -lt $dl) {
            try { $h = Invoke-RestMethod "http://127.0.0.1:8000/health" -TimeoutSec 3; Write-Host "[UP]    kxm-ai :8000" -ForegroundColor Green; break } catch { Start-Sleep -Milliseconds 1500 }
        }
    } else {
        Write-Host "[FAIL] kxm-ai 启动失败 rc=$($aiRes.ReturnValue)" -ForegroundColor Red
    }
} else {
    Write-Host "[SKIP] AI venv 不存在" -ForegroundColor Yellow
}

# 前端 dev server：Vite 默认只听 localhost(::1)，必须显式 --host 127.0.0.1，否则 127.0.0.1:5173 连不上
$nodeExe = 'D:\dev\nodejs\node.exe'
if ((Test-Path $nodeExe) -and (Test-Path $webDir)) {
    $webLog = Join-Path $logDir 'kxm-web.log'
    $webRes = Start-Detached $nodeExe @('node_modules\vite\bin\vite.js', '--host', '127.0.0.1', '--port', '5173') $webDir $webLog "$webLog.err"
    if ($webRes.ReturnValue -eq 0) {
        Write-Host "[START] kxm-web (launcher pid=$($webRes.ProcessId)) -> :5173 (log: $webLog)" -ForegroundColor Green
        $deadline = (Get-Date).AddSeconds(90)
        while ((Get-Date) -lt $deadline) {
            try { $null = Invoke-WebRequest 'http://127.0.0.1:5173' -UseBasicParsing -TimeoutSec 3; Write-Host "[UP]    kxm-web :5173" -ForegroundColor Green; break } catch { Start-Sleep -Milliseconds 1500 }
        }
    } else {
        Write-Host "[FAIL] kxm-web 启动失败 rc=$($webRes.ReturnValue)" -ForegroundColor Red
    }
} else {
    Write-Host "[SKIP] 前端未启动（node 或 web 目录不存在）" -ForegroundColor Yellow
}

Write-Host "`n跑一次自检..." -ForegroundColor Cyan
& (Join-Path $PSScriptRoot 'smoke.ps1')