# P1-6 one-click full regression entry.
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File docs\all-check.ps1
#   ... -List                       # show suite list
#   ... -Only smoke.ps1,infra-check.ps1 -SkipPreflight   # run subset
#   ... -SkipPreflight -SkipJUnit -SkipSql -SkipFrontend # skip optional parts
param(
    [string[]]$Only = @(),
    [switch]$SkipPreflight,
    [switch]$SkipJUnit,
    [switch]$SkipSql,
    [switch]$SkipFrontend,
    [int]$TimeoutMinutes = 10,
    [switch]$List
)

$ErrorActionPreference = 'Continue'
if (Test-Path variable:PSNativeCommandUseErrorActionPreference) { $PSNativeCommandUseErrorActionPreference = $false }

$docs = $PSScriptRoot
$root = Split-Path -Parent $docs
$backend = Join-Path $root 'backend'
$logRoot = Join-Path $docs 'logs\all-check'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$runDir = Join-Path $logRoot ("run-" + $stamp)
$summaryPath = Join-Path $runDir 'summary.txt'
$latestPath = Join-Path $logRoot 'latest.txt'
$mvn = 'C:\dev\apache-maven-3.10.0\bin\mvn.cmd'
$javaHome = 'C:\Program Files\Java\jdk-21.0.11'
$python = Join-Path $root 'ai\.venv\Scripts\python.exe'

# Ordered suite definitions. Fault-injection suites stay before concurrency/question/AI/frontend.
$suites = @(
    @{ Name = 'infra-check.ps1';           Type = 'ps1'; Min = 3 },
    @{ Name = 'junit';                     Type = 'junit'; Min = 8 },
    @{ Name = 'sql-idem.ps1';              Type = 'sql'; Min = 8 },
    @{ Name = 'smoke.ps1';                 Type = 'ps1'; Min = 5 },
    @{ Name = 'auth-check.ps1';            Type = 'ps1'; Min = 5 },
    @{ Name = 'auth-edge.ps1';             Type = 'ps1'; Min = 6 },
    @{ Name = 'rbac-matrix.ps1';           Type = 'ps1'; Min = 6 },
    @{ Name = 'course-paper-boundary.ps1'; Type = 'ps1'; Min = 6 },
    @{ Name = 'gateway-isolation.ps1';     Type = 'ps1'; Min = 5 },
    @{ Name = 'F2b-check.ps1';             Type = 'ps1'; Min = 5 },
    @{ Name = 'F2c-check.ps1';             Type = 'ps1'; Min = 5 },
    @{ Name = 'F2c-boundary.ps1';          Type = 'ps1'; Min = 5 },
    @{ Name = 'F2c-consistency.ps1';       Type = 'ps1'; Min = 5 },
    @{ Name = 'F3-check.ps1';              Type = 'ps1'; Min = 10 },
    @{ Name = 'F3-boundary.ps1';           Type = 'ps1'; Min = 15 },
    @{ Name = 'F3-fault.ps1';              Type = 'ps1'; Min = 10 },
    @{ Name = 'fault-java.ps1';            Type = 'ps1'; Min = 12 },
    @{ Name = 'ai-p1.ps1';                 Type = 'ps1'; Min = 10 },
    @{ Name = 'concurrency-p1.ps1';        Type = 'ps1'; Min = 8 },
    @{ Name = 'question-p1.ps1';           Type = 'ps1'; Min = 8 },
    @{ Name = 'kb-p1.ps1';                 Type = 'ps1'; Min = 40 },
    @{ Name = 'batch0-check.ps1';           Type = 'ps1'; Min = 5 },
    @{ Name = 'A1-check.ps1';              Type = 'ps1'; Min = 20 },
    @{ Name = 'frontend-p1.py';            Type = 'py';  Min = 10 },
    @{ Name = 'fe-batch0-smoke.mjs';       Type = 'node'; Min = 5 },
    @{ Name = 'fe-A1-smoke.mjs';           Type = 'node'; Min = 10 },
    @{ Name = 'A2-check.ps1';              Type = 'ps1'; Min = 20 },
    @{ Name = 'fe-A2-smoke.mjs';           Type = 'node'; Min = 10 },
    @{ Name = 'R1-check.ps1';              Type = 'ps1'; Min = 15 },
    @{ Name = 'fe-R1-smoke.mjs';           Type = 'node'; Min = 10 },
    @{ Name = 'R2-check.ps1';              Type = 'ps1'; Min = 15 },
    @{ Name = 'fe-R2-smoke.mjs';           Type = 'node'; Min = 10 },
    @{ Name = 'fe-R2.5-smoke.mjs';         Type = 'node'; Min = 10 },
    @{ Name = 'R2.6-check.ps1';            Type = 'ps1'; Min = 10 },
    @{ Name = 'fe-R2.6-smoke.mjs';         Type = 'node'; Min = 10 },
    @{ Name = 'R3-check.ps1';              Type = 'ps1'; Min = 10 },
    @{ Name = 'fe-R3-smoke.mjs';           Type = 'node'; Min = 10 }
)

if ($SkipJUnit) { $suites = @($suites | Where-Object { $_.Type -ne 'junit' }) }
if ($SkipSql)   { $suites = @($suites | Where-Object { $_.Type -ne 'sql' }) }
if ($SkipFrontend) { $suites = @($suites | Where-Object { $_.Name -ne 'frontend-p1.py' -and $_.Type -ne 'node' }) }

if ($Only.Count -gt 0) {
    $wanted = @()
    foreach ($o in $Only) {
        foreach ($x in ($o -split ',')) { if ($x.Trim()) { $wanted += $x.Trim() } }
    }
    $picked = @()
    foreach ($w in $wanted) {
        $hit = @($suites | Where-Object { $_.Name -eq $w -or ($_.Name -like ($w + '.*')) -or ($w -eq 'junit' -and $_.Type -eq 'junit') })
        if ($hit.Count -eq 0) {
            Write-Host ("[ERROR] unknown suite: " + $w) -ForegroundColor Red
            Write-Host ("Available: " + (($suites | ForEach-Object { $_.Name }) -join ', '))
            exit 2
        }
        foreach ($h in $hit) { if ($picked -notcontains $h) { $picked += $h } }
    }
    # keep original order
    $suites = @($suites | Where-Object { $picked -contains $_ })
}

if ($List) {
    $i = 0
    foreach ($s in $suites) { $i++; Write-Host ("{0,2}. {1}  [{2}, timeout={3}m]" -f $i, $s.Name, $s.Type, $s.Min) }
    exit 0
}

New-Item -ItemType Directory -Force -Path $runDir | Out-Null
# Keep the last 15 run folders to avoid unbounded growth
try {
    Get-ChildItem $logRoot -Directory -Filter 'run-*' | Sort-Object Name -Descending | Select-Object -Skip 15 | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
} catch { }

function Read-SharedText([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return '' }
    $fs = $null
    try {
        $fs = [IO.File]::Open($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
        $ms = New-Object IO.MemoryStream
        $fs.CopyTo($ms)
        $bytes = $ms.ToArray()
    } catch {
        return ''
    } finally {
        if ($fs) { $fs.Close() }
    }
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
        return [Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
    }
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        return [Text.Encoding]::UTF8.GetString($bytes, 3, $bytes.Length - 3)
    }
    $utf8 = (New-Object Text.UTF8Encoding($false, $false)).GetString($bytes)
    if ($utf8.IndexOf([char]0xFFFD) -lt 0) { return $utf8 }
    try { return [Text.Encoding]::GetEncoding(936).GetString($bytes) } catch { return $utf8 }
}

function Parse-Counts([string]$text) {
    if (-not $text) { return [pscustomobject]@{ Pass = 0; Fail = 0; Found = $false } }
    $clean = [regex]::Replace($text, "\x1b\[[0-9;]*m", "")
    $m = [regex]::Matches($clean, 'SUMMARY\s+PASS=(\d+)\s+FAIL=(\d+)')
    if ($m.Count -eq 0) { $m = [regex]::Matches($clean, 'PASS=(\d+)\s+FAIL=(\d+)') }
    if ($m.Count -eq 0) { $m = [regex]::Matches($clean, 'RESULT:\s*(\d+)\s+passed,\s*(\d+)\s+failed') }
    if ($m.Count -eq 0) { $m = [regex]::Matches($clean, 'RESULT:\s*(\d+)\s+passed,\s+(\d+)\s+failed') }
    if ($m.Count -gt 0) {
        $last = $m[$m.Count - 1]
        return [pscustomobject]@{ Pass = [int]$last.Groups[1].Value; Fail = [int]$last.Groups[2].Value; Found = $true }
    }
    $p = ([regex]::Matches($clean, '(?m)^\[PASS\]')).Count
    $f = ([regex]::Matches($clean, '(?m)^\[FAIL\]')).Count
    if ($p -gt 0 -or $f -gt 0) { return [pscustomobject]@{ Pass = $p; Fail = $f; Found = $true } }
    return [pscustomobject]@{ Pass = 0; Fail = 0; Found = $false }
}

function Test-Tcp([string]$h, [int]$p, [int]$ms = 1500) {
    $c = New-Object System.Net.Sockets.TcpClient
    try {
        $iar = $c.BeginConnect($h, $p, $null, $null)
        if (-not $iar.AsyncWaitHandle.WaitOne($ms)) { return $false }
        $c.EndConnect($iar); return $true
    } catch { return $false } finally { $c.Close() }
}

function Wait-Proc($proc, [int]$minutes) {
    $deadline = (Get-Date).AddMinutes($minutes)
    while ($true) {
        try { $proc.Refresh() } catch { }
        if ($proc.HasExited) { return $false }
        if ((Get-Date) -ge $deadline) { return $true }
        Start-Sleep -Milliseconds 500
    }
}

function Stop-ProcTree($proc) {
    try { & taskkill.exe /PID $proc.Id /T /F 2>$null | Out-Null } catch { }
    Start-Sleep -Milliseconds 800
}

$results = @()

function Add-Result([string]$name, [string]$type, $exit, [int]$pass, [int]$fail, [double]$secs, [string]$log, [string]$note = '') {
    $status = 'PASS'
    if ($exit -eq 'TIMEOUT') { $status = 'TIMEOUT' }
    elseif ($exit -ne 0 -or $fail -gt 0 -or $pass -le 0) { $status = 'FAIL' }
    $script:results += [pscustomobject]@{
        Name = $name; Type = $type; Status = $status; Pass = $pass; Fail = $fail; Exit = $exit; Secs = [Math]::Round($secs, 1); Log = $log; Note = $note
    }
    $color = if ($status -eq 'PASS') { 'Green' } elseif ($status -eq 'TIMEOUT') { 'Yellow' } else { 'Red' }
    Write-Host ("[{0}] {1}  pass={2} fail={3} exit={4} ({5}s)" -f $status, $name, $pass, $fail, $exit, [Math]::Round($secs, 1)) -ForegroundColor $color
}

# ---------------- preflight ----------------
if (-not $SkipPreflight) {
    Write-Host "== preflight: services / middleware ==" -ForegroundColor Cyan
    $pfLines = New-Object System.Collections.ArrayList
    $pfPass = 0; $pfFail = 0
    function Pf([string]$name, [bool]$ok, [string]$detail, $lines) {
        if ($ok) { $script:pfPass++; $l = ("[PASS] {0} {1}" -f $name, $detail) }
        else { $script:pfFail++; $l = ("[FAIL] {0} {1}" -f $name, $detail) }
        [void]$lines.Add($l); Write-Host $l
    }
    function HttpOk([string]$url) {
        try { $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 4; return @{ ok = ($r.StatusCode -eq 200); detail = ("http=" + $r.StatusCode) } }
        catch { return @{ ok = $false; detail = $_.Exception.Message } }
    }
    $httpChecks = @(
        @('gateway-8899', 'http://127.0.0.1:8899/actuator/health'),
        @('auth-9001', 'http://127.0.0.1:9001/actuator/health'),
        @('system-9002', 'http://127.0.0.1:9002/actuator/health'),
        @('course-9003', 'http://127.0.0.1:9003/actuator/health'),
        @('exam-9004', 'http://127.0.0.1:9004/actuator/health'),
        @('question-9005', 'http://127.0.0.1:9005/actuator/health'),
        @('score-9006', 'http://127.0.0.1:9006/actuator/health'),
        @('ai-8000', 'http://127.0.0.1:8000/health'),
        @('web-5173', 'http://127.0.0.1:5173/'),
        @('nacos-vm-8848', 'http://192.168.100.128:8848/nacos/v1/ns/operator/metrics')
    )
    foreach ($h in $httpChecks) {
        $r = HttpOk $h[1]
        Pf $h[0] $r.ok $r.detail $pfLines
    }
    Pf 'mysql-3306' (Test-Tcp '127.0.0.1' 3306) 'tcp 127.0.0.1:3306' $pfLines
    Pf 'qdrant-vm-6333' (Test-Tcp '192.168.100.128' 6333) 'tcp 192.168.100.128:6333' $pfLines
    Pf 'minio-vm-9100' (Test-Tcp '192.168.100.128' 9100) 'tcp 192.168.100.128:9100' $pfLines
    Pf 'rocketmq-vm-9876' (Test-Tcp '192.168.100.128' 9876) 'tcp 192.168.100.128:9876' $pfLines
    $pfLog = Join-Path $runDir 'preflight.log'
    $pfLines.Add(("RESULT: {0} passed, {1} failed" -f $pfPass, $pfFail)) | Out-Null
    [IO.File]::WriteAllText($pfLog, ($pfLines -join "`r`n") + "`r`n", (New-Object Text.UTF8Encoding($false)))
    Add-Result 'preflight' 'preflight' $(if ($pfFail -gt 0) { 1 } else { 0 }) $pfPass $pfFail 0 $pfLog
    if ($pfFail -gt 0) {
        Write-Host "Preflight failed: start services first (docs\start-all.ps1) and check VM 192.168.100.128." -ForegroundColor Red
        $sumLines = @()
        foreach ($r in $results) { $sumLines += ("{0} | {1} | pass={2} fail={3} exit={4} | {5}s | {6}" -f $r.Name, $r.Status, $r.Pass, $r.Fail, $r.Exit, $r.Secs, $r.Log) }
        $sumLines += "ALL-CHECK: ABORTED AT PREFLIGHT"
        [IO.File]::WriteAllText($summaryPath, ($sumLines -join "`r`n") + "`r`n", (New-Object Text.UTF8Encoding($false)))
        [IO.File]::WriteAllText($latestPath, ($sumLines -join "`r`n") + "`r`n", (New-Object Text.UTF8Encoding($false)))
        exit 2
    }
}

# ---------------- suite runners ----------------
function Run-Ps1Suite($s) {
    $file = Join-Path $docs $s.Name
    $log = Join-Path $runDir ($s.Name + '.log')
    $err = Join-Path $runDir ($s.Name + '.err.log')
    $sw = [Diagnostics.Stopwatch]::StartNew()
    if (-not (Test-Path -LiteralPath $file)) {
        Add-Result $s.Name 'ps1' 127 0 0 $sw.Elapsed.TotalSeconds $log "missing script"
        return
    }
    $wrapper = "try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding(`$false) } catch {}; `$OutputEncoding = New-Object Text.UTF8Encoding(`$false); & '$file'"
    $proc = Start-Process powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $wrapper) -WorkingDirectory $docs -RedirectStandardOutput $log -RedirectStandardError $err -WindowStyle Hidden -PassThru
    $null = $proc.Handle
    $timeout = Wait-Proc $proc $s.Min
    if ($timeout) {
        Stop-ProcTree $proc
        Add-Result $s.Name 'ps1' 'TIMEOUT' 0 0 $sw.Elapsed.TotalSeconds $log
        return
    }
    $sw.Stop()
    $exit = $proc.ExitCode
    $txt = Read-SharedText $log
    $c = Parse-Counts $txt
    $extraFail = ([regex]::Matches($txt, '(?m)^\[FAIL\]')).Count
    $fail = [Math]::Max($c.Fail, $extraFail)
    $note = ''
    if ($exit -ne 0 -and $err -and (Test-Path $err)) {
        $et = (Read-SharedText $err).Trim()
        if ($et) { $note = $et.Substring(0, [Math]::Min(120, $et.Length)) }
    }
    Add-Result $s.Name 'ps1' $exit $c.Pass $fail $sw.Elapsed.TotalSeconds $log $note
}

function Run-PySuite($s) {
    $pyScript = Join-Path $docs $s.Name
    $log = Join-Path $runDir ($s.Name + '.log')
    $err = Join-Path $runDir ($s.Name + '.err.log')
    $sw = [Diagnostics.Stopwatch]::StartNew()
    if (-not (Test-Path -LiteralPath $python)) {
        Add-Result $s.Name 'py' 127 0 0 $sw.Elapsed.TotalSeconds $log "missing python venv"
        return
    }
    $proc = Start-Process $python -ArgumentList @($pyScript) -WorkingDirectory $docs -RedirectStandardOutput $log -RedirectStandardError $err -WindowStyle Hidden -PassThru
    $null = $proc.Handle
    $timeout = Wait-Proc $proc $s.Min
    if ($timeout) {
        Stop-ProcTree $proc
        Add-Result $s.Name 'py' 'TIMEOUT' 0 0 $sw.Elapsed.TotalSeconds $log
        return
    }
    $sw.Stop()
    $exit = $proc.ExitCode
    $txt = Read-SharedText $log
    $c = Parse-Counts $txt
    $extraFail = ([regex]::Matches($txt, '(?m)^\[FAIL\]')).Count
    $fail = [Math]::Max($c.Fail, $extraFail)
    Add-Result $s.Name 'py' $exit $c.Pass $fail $sw.Elapsed.TotalSeconds $log
}

function Run-NodeSuite($s) {
    $nodeExe = 'D:\dev\nodejs\node.exe'
    $nodeScript = Join-Path $docs $s.Name
    $log = Join-Path $runDir ($s.Name + '.log')
    $err = Join-Path $runDir ($s.Name + '.err.log')
    $sw = [Diagnostics.Stopwatch]::StartNew()
    if (-not (Test-Path -LiteralPath $nodeExe)) {
        Add-Result $s.Name 'node' 127 0 0 $sw.Elapsed.TotalSeconds $log "missing node.exe"
        return
    }
    $proc = Start-Process $nodeExe -ArgumentList @('--experimental-websocket', $nodeScript) -WorkingDirectory $docs -RedirectStandardOutput $log -RedirectStandardError $err -WindowStyle Hidden -PassThru
    $null = $proc.Handle
    $timeout = Wait-Proc $proc $s.Min
    if ($timeout) {
        Stop-ProcTree $proc
        Add-Result $s.Name 'node' 'TIMEOUT' 0 0 $sw.Elapsed.TotalSeconds $log
        return
    }
    $sw.Stop()
    $exit = $proc.ExitCode
    $txt = Read-SharedText $log
    $c = Parse-Counts $txt
    $extraFail = ([regex]::Matches($txt, '(?m)^\[FAIL\]')).Count
    $fail = [Math]::Max($c.Fail, $extraFail)
    Add-Result $s.Name 'node' $exit $c.Pass $fail $sw.Elapsed.TotalSeconds $log
}

function Run-SqlSuite($s) {
    $file = Join-Path $docs $s.Name
    $log = Join-Path $runDir ($s.Name + '.log')
    $err = Join-Path $runDir ($s.Name + '.err.log')
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $wrapper = "try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding(`$false) } catch {}; `$OutputEncoding = New-Object Text.UTF8Encoding(`$false); & '$file'"
    $proc = Start-Process powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $wrapper) -WorkingDirectory $docs -RedirectStandardOutput $log -RedirectStandardError $err -WindowStyle Hidden -PassThru
    $null = $proc.Handle
    $timeout = Wait-Proc $proc $s.Min
    if ($timeout) {
        Stop-ProcTree $proc
        Add-Result $s.Name 'sql' 'TIMEOUT' 0 0 $sw.Elapsed.TotalSeconds $log
        return
    }
    $sw.Stop()
    $exit = $proc.ExitCode
    $txt = Read-SharedText $log
    $c = Parse-Counts $txt
    $extraFail = ([regex]::Matches($txt, '(?m)^\[FAIL\]|^FAIL ')).Count
    $fail = [Math]::Max($c.Fail, $extraFail)
    Add-Result $s.Name 'sql' $exit $c.Pass $fail $sw.Elapsed.TotalSeconds $log
}

function Run-JUnitSuite($s) {
    $log = Join-Path $runDir 'junit.log'
    $err = Join-Path $runDir 'junit.err.log'
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $env:JAVA_HOME = $javaHome
    # clear old reports so counts are from this run only
    try { Get-ChildItem -Path (Join-Path $backend '*\target\surefire-reports') -Directory -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue } catch { }
    $arguments = "/c $mvn test -Dstyle.color=never"
    $proc = Start-Process cmd.exe -ArgumentList $arguments -WorkingDirectory $backend -RedirectStandardOutput $log -RedirectStandardError $err -WindowStyle Hidden -PassThru
    $null = $proc.Handle
    $timeout = Wait-Proc $proc $s.Min
    if ($timeout) {
        Stop-ProcTree $proc
        Add-Result 'junit' 'junit' 'TIMEOUT' 0 0 $sw.Elapsed.TotalSeconds $log
        return
    }
    $sw.Stop()
    $exit = $proc.ExitCode
    $pass = 0; $fail = 0
    $xmls = @(Get-ChildItem -Path (Join-Path $backend '*\target\surefire-reports\TEST-*.xml') -ErrorAction SilentlyContinue)
    foreach ($xf in $xmls) {
        try {
            [xml]$x = [IO.File]::ReadAllText($xf.FullName, [Text.Encoding]::UTF8)
            $ts = $x.testsuite
            $pass += [int]$ts.tests - [int]$ts.failures - [int]$ts.errors - [int]$ts.skipped
            $fail += [int]$ts.failures + [int]$ts.errors
        } catch { }
    }
    if ($xmls.Count -eq 0) {
        $txt = Read-SharedText $log
        $m = [regex]::Matches($txt, 'Tests run:\s*(\d+),\s*Failures:\s*(\d+),\s*Errors:\s*(\d+),\s*Skipped:\s*(\d+)')
        if ($m.Count -gt 0) {
            $last = $m[$m.Count - 1]
            $tot = [int]$last.Groups[1].Value; $f = [int]$last.Groups[2].Value; $e = [int]$last.Groups[3].Value; $sk = [int]$last.Groups[4].Value
            $pass = $tot - $f - $e - $sk; $fail = $f + $e
        }
    }
    Add-Result 'junit' 'junit' $exit $pass $fail $sw.Elapsed.TotalSeconds $log
}

Write-Host ("== all-check start: {0} suites -> {1} ==" -f $suites.Count, $runDir) -ForegroundColor Cyan
$runStart = Get-Date

foreach ($s in $suites) {
    Write-Host ("`n>>> " + $s.Name) -ForegroundColor Cyan
    switch ($s.Type) {
        'ps1'   { Run-Ps1Suite $s }
        'py'    { Run-PySuite $s }
        'node'  { Run-NodeSuite $s }
        'sql'   { Run-SqlSuite $s }
        'junit' { Run-JUnitSuite $s }
    }
}

$totalPass = 0; $totalFail = 0; $bad = @()
foreach ($r in $results) {
    $totalPass += $r.Pass
    $totalFail += $r.Fail
    if ($r.Status -ne 'PASS') { $bad += $r.Name }
}
$lines = @()
$lines += ("ALL-CHECK RUN " + $stamp)
$lines += ("Duration: " + [Math]::Round(((Get-Date) - $runStart).TotalSeconds, 1) + "s")
$lines += ("Suites: " + $results.Count + " | SuitesPassed: " + ($results.Count - $bad.Count) + " | SuitesFailed: " + $bad.Count)
$lines += ("Checks: PASS=" + $totalPass + " FAIL=" + $totalFail)
$lines += ''
$lines += 'Suite | Status | Pass | Fail | Exit | Secs | Log | Note'
$lines += '------|--------|------|------|------|------|-----|-----'
foreach ($r in $results) {
    $lines += ("{0} | {1} | {2} | {3} | {4} | {5} | {6} | {7}" -f $r.Name, $r.Status, $r.Pass, $r.Fail, $r.Exit, $r.Secs, $r.Log, $r.Note)
}
$lines += ''
if ($bad.Count -eq 0) { $lines += 'RESULT: ALL PASS' } else { $lines += ('RESULT: FAILED -> ' + ($bad -join ', ')) }

$summaryText = ($lines -join "`r`n") + "`r`n"
[IO.File]::WriteAllText($summaryPath, $summaryText, (New-Object Text.UTF8Encoding($false)))
[IO.File]::WriteAllText($latestPath, $summaryText, (New-Object Text.UTF8Encoding($false)))

Write-Host ""
foreach ($l in $lines) { Write-Host $l }
if ($bad.Count -gt 0) { exit 1 }
exit 0