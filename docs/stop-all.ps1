# 停止课小喵全部服务（只杀本项目的 java / uvicorn 进程，不动其他程序）
$targets = @('kxm-auth', 'kxm-system', 'kxm-course', 'kxm-exam', 'kxm-question', 'kxm-score', 'kxm-gateway')

Get-CimInstance Win32_Process -Filter "Name = 'java.exe'" | ForEach-Object {
    $cmd = $_.CommandLine
    if ($cmd -and ($targets | Where-Object { $cmd -like "*$_*" })) {
        Write-Host "[STOP] java PID=$($_.ProcessId) $cmd" -ForegroundColor Yellow
        Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
    }
}

Get-CimInstance Win32_Process -Filter "Name = 'python.exe'" | ForEach-Object {
    if ($_.CommandLine -and $_.CommandLine -like '*uvicorn*app.main:app*') {
        Write-Host "[STOP] python PID=$($_.ProcessId)" -ForegroundColor Yellow
        Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
    }
}

Get-CimInstance Win32_Process -Filter "Name = 'node.exe'" | ForEach-Object {
    if ($_.CommandLine -and $_.CommandLine -like '*vite.js*5173*') {
        Write-Host "[STOP] node PID=$($_.ProcessId) (vite)" -ForegroundColor Yellow
        Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "已停止本项目的服务进程。" -ForegroundColor Green