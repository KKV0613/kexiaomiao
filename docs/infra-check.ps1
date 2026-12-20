# F1 infra check. Usage: powershell -File docs\infra-check.ps1 [-Vm 192.168.100.128]
param([string]$Vm = "192.168.100.128")

$pass = 0; $fail = 0
function Chk($name, $ok, $detail) {
    if ($ok) { $script:pass++; Write-Host ("[PASS] {0} {1}" -f $name, $detail) }
    else     { $script:fail++; Write-Host ("[FAIL] {0} {1}" -f $name, $detail) }
}

function PortOpen($host_, $port) {
    $c = New-Object System.Net.Sockets.TcpClient
    try {
        $iar = $c.BeginConnect($host_, $port, $null, $null)
        if (-not $iar.AsyncWaitHandle.WaitOne(3000)) { return $false }
        $c.EndConnect($iar); return $true
    } catch { return $false } finally { $c.Close() }
}

Write-Host "== F1 infra check against $Vm =="

Chk "qdrant-port"   (PortOpen $Vm 6333) "6333"
Chk "minio-s3-port" (PortOpen $Vm 9100) "9100"
Chk "minio-console" (PortOpen $Vm 9101) "9101"
Chk "rocketmq-port" (PortOpen $Vm 9876) "9876"

try {
    $r = Invoke-WebRequest -Uri "http://$Vm`:6333/collections" -UseBasicParsing -TimeoutSec 5
    Chk "qdrant-api" ($r.StatusCode -eq 200) $r.Content.Substring(0, [Math]::Min(120, $r.Content.Length))
} catch { Chk "qdrant-api" $false $_.Exception.Message }

try {
    $r = Invoke-WebRequest -Uri "http://$Vm`:9100/minio/health/live" -UseBasicParsing -TimeoutSec 5
    Chk "minio-health" ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
} catch { Chk "minio-health" $false $_.Exception.Message }

Write-Host ""
Write-Host ("RESULT: {0} passed, {1} failed" -f $pass, $fail)
if ($fail -gt 0) { exit 1 } else { exit 0 }