# P0-5 Java 微服务间 / 注册中心故障注入（红灯先行）
# 段 A: kxm-question 宕机  段 B: kxm-exam 宕机  段 C: kxm-score 宕机
# 段 D: Nacos(VM docker 容器 nacos) 宕机与恢复  段 E: MySQL 宕机（无管理员权限时 SKIP，脚本会打印说明）
# 每段自带恢复；整个脚本 finally 里再兜底恢复全部服务/Nacos 并清理测试数据
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File docs\fault-java.ps1
$ErrorActionPreference = 'Stop'
$root = 'E:\大学论文\code\repo_check\kexiaomiao'
$backend = Join-Path $root 'backend'
$logDir = Join-Path $root 'docs\logs'
$java = 'C:\Program Files\Java\jdk-21.0.11\bin\java.exe'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$base = 'http://127.0.0.1:8899/api'
$nacosIp = '192.168.100.128'
$nacosBase = "http://$nacosIp`:8848/nacos"
$utf8NoBom = New-Object Text.UTF8Encoding $false
$pass = 0; $fail = 0; $skip = 0

function T([string]$name, [bool]$ok, [string]$detail = '') {
    if ($ok) { Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green; $script:pass++ }
    else { Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red; $script:fail++ }
}
function Skip([string]$name, [string]$why) {
    Write-Host ("[SKIP] {0}  {1}" -f $name, $why) -ForegroundColor Yellow; $script:skip++
}

function Http([string]$method, [string]$path, [string]$token = '', [string]$body = $null, [int]$timeoutSec = 25) {
    $out = [IO.Path]::GetTempFileName(); $in = $null
    try {
        $a = @('-s', '-o', $out, '-w', '%{http_code}', '-m', "$timeoutSec", '-X', $method, "$base$path")
        if ($token) { $a += @('-H', "Authorization: Bearer $token") }
        if ($null -ne $body) {
            $in = [IO.Path]::GetTempFileName()
            [IO.File]::WriteAllText($in, $body, $utf8NoBom)
            $a += @('-H', 'Content-Type: application/json', '--data-binary', "@$in")
        }
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $code = & curl.exe @a
        $sw.Stop()
        $txt = ''
        if (Test-Path $out) { $txt = [IO.File]::ReadAllText($out, [Text.Encoding]::UTF8) }
        $obj = $null
        try { if ($txt) { $obj = $txt | ConvertFrom-Json } } catch { }
        $pcode = $null; $pmsg = ''
        if ($null -ne $obj) {
            if ($obj.PSObject.Properties['code']) { $pcode = [int]$obj.code }
            if ($obj.PSObject.Properties['msg']) { $pmsg = [string]$obj.msg }
        }
        return [pscustomobject]@{ Status = [int]$code; Text = $txt; Json = $obj; Code = $pcode; Msg = $pmsg; Ms = [int]$sw.ElapsedMilliseconds }
    } finally {
        Remove-Item $out -Force -ErrorAction SilentlyContinue
        if ($in) { Remove-Item $in -Force -ErrorAction SilentlyContinue }
    }
}

function LoginToken([string]$u, [string]$p) {
    $r = Http 'POST' '/auth/login' '' (@{ username = $u; password = $p } | ConvertTo-Json -Compress)
    if ($r.Json -and $r.Json.data) { return [string]$r.Json.data.token }
    return ''
}

function Sql([string]$db, [string]$sql) {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { return (& $mysql -uroot -p12345 -D $db --default-character-set=utf8mb4 -N -B -e $sql 2>$null) }
    finally { $ErrorActionPreference = $old }
}

function SshVm([string]$cmd) {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { return (& ssh -i "$env:USERPROFILE\.ssh\id_rsa" -o ConnectTimeout=10 -o StrictHostKeyChecking=no -o BatchMode=yes "root@$nacosIp" $cmd 2>&1 | Out-String) }
    finally { $ErrorActionPreference = $old }
}

function Start-Detached($file, $argList, $workDir, $outLog, $errLog) {
    $quoted = ($argList | ForEach-Object { "'" + ($_ -replace "'", "''") + "'" }) -join ','
    $inner = "Start-Process -FilePath '{0}' -ArgumentList @({1}) -RedirectStandardOutput '{2}' -RedirectStandardError '{3}' -WindowStyle Hidden" -f $file, $quoted, $outLog, $errLog
    if ($workDir) { $inner += " -WorkingDirectory '$workDir'" }
    $cmd = "powershell.exe -NoProfile -WindowStyle Hidden -Command `"$inner`""
    return (Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = $cmd })
}

function Port-Listening([int]$port) {
    $c = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
    return ($null -ne $c)
}

function Kill-Port([int]$port) {
    $c = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { Stop-Process -Id $c.OwningProcess -Force -ErrorAction SilentlyContinue; return [int]$c.OwningProcess }
    return 0
}

function Wait-PortDown([int]$port, [int]$sec = 15) {
    $dl = (Get-Date).AddSeconds($sec)
    while ((Get-Date) -lt $dl) { if (-not (Port-Listening $port)) { return $true }; Start-Sleep -Milliseconds 400 }
    return (-not (Port-Listening $port))
}

function Start-Svc([string]$name, [int]$port, [int]$timeoutSec = 150) {
    if (Port-Listening $port) { return $true }
    $jar = Join-Path $backend "$name\target\$name-1.0.0.jar"
    $log = Join-Path $logDir "$name.log"
    $res = Start-Detached $java @('-Xms256m', '-Xmx512m', '-Dfile.encoding=UTF-8', '-jar', $jar) $null $log "$log.err"
    if ($res.ReturnValue -ne 0) { Write-Host "[FAIL] 启动 $name rc=$($res.ReturnValue)" -ForegroundColor Red; return $false }
    $dl = (Get-Date).AddSeconds($timeoutSec)
    while ((Get-Date) -lt $dl) {
        try {
            $h = Invoke-RestMethod "http://127.0.0.1:$port/actuator/health" -TimeoutSec 3
            if ($h.status -eq 'UP') { Write-Host "[UP]    $name :$port" -ForegroundColor Green; return $true }
        } catch { }
        Start-Sleep -Milliseconds 1500
    }
    # 等不到再起一次（参照 start-all）
    $res2 = Start-Detached $java @('-Xms256m', '-Xmx512m', '-Dfile.encoding=UTF-8', '-jar', $jar) $null $log "$log.err"
    $dl = (Get-Date).AddSeconds($timeoutSec)
    while ((Get-Date) -lt $dl) {
        try {
            $h = Invoke-RestMethod "http://127.0.0.1:$port/actuator/health" -TimeoutSec 3
            if ($h.status -eq 'UP') { Write-Host "[UP]    $name :$port (retry)" -ForegroundColor Green; return $true }
        } catch { }
        Start-Sleep -Milliseconds 1500
    }
    Write-Host "[TIMEOUT] $name :$port 未就绪" -ForegroundColor Red
    return $false
}

function Get-NacosToken {
    try {
        $r = Invoke-RestMethod -Method Post -Uri "$nacosBase/v1/auth/login" -Body @{ username = 'nacos'; password = 'nacos' } -TimeoutSec 5
        return [string]$r.accessToken
    } catch { return '' }
}

function Wait-NacosUp([int]$sec = 120) {
    $dl = (Get-Date).AddSeconds($sec)
    while ((Get-Date) -lt $dl) {
        if (Get-NacosToken) { return $true }
        Start-Sleep -Seconds 2
    }
    return $false
}

function Nacos-HealthyCount([string]$svc, [string]$tk) {
    try {
        $j = Invoke-RestMethod "$nacosBase/v1/ns/instance/list?serviceName=$svc&groupName=DEFAULT_GROUP&namespaceId=public&accessToken=$tk" -TimeoutSec 5
        $n = 0
        foreach ($h in @($j.hosts)) { if ($h.healthy -eq $true -and $h.enabled -eq $true) { $n++ } }
        return $n
    } catch { return -1 }
}

function Cleanup-TempPaper([long]$examId) {
    if ($examId -le 0) { return }
    Sql 'kxm_exam' "DELETE FROM exam_answer WHERE exam_record_id IN (SELECT id FROM exam_examination_record WHERE examination_id=$examId)" | Out-Null
    Sql 'kxm_exam' "DELETE FROM exam_examination_record WHERE examination_id=$examId" | Out-Null
    Sql 'kxm_exam' "DELETE FROM exam_examination_subject WHERE examination_id=$examId" | Out-Null
    Sql 'kxm_exam' "DELETE FROM exam_examination WHERE id=$examId" | Out-Null
}

$admin = LoginToken 'admin' 'admin123'
$teacher = LoginToken 'teacher' 'teacher123'
$student = LoginToken 'student' 'student123'
if (-not $admin -or -not $teacher -or -not $student) { Write-Host '前置失败：登录不通，先确认服务在跑' -ForegroundColor Red; exit 2 }

$faultPid = 0
$nacosStopped = $false
try {
    # 0. 基线 + 准备一张临时故障卷（隔离测试数据，不碰真实试卷）
    $r0 = Http 'GET' '/exam/paper/1' $teacher
    $q0 = Http 'GET' '/exam/subject/stats' $teacher
    T '0 基线：试卷/题库正常' ($r0.Code -eq 200 -and $r0.Json.data.questionCount -eq 5 -and $q0.Code -eq 200) "qc=$($r0.Json.data.questionCount) stats=$($q0.Json.data.single)"
    $rq = Http 'GET' '/exam/subject/page?type=0&pageNum=1&pageSize=1' $teacher
    $qid = [long]$rq.Json.data.list[0].id
    $rp = Http 'POST' '/exam/paper' $teacher (@{ examinationName = '故障卷-隔离测试'; status = 1; durationMinute = 30; maxExamCnt = 0; subjects = @(@{ type = 0; id = $qid }) } | ConvertTo-Json -Compress -Depth 6)
    $faultPid = if ($rp.Json -and $rp.Json.data) { [long]$rp.Json.data } else { 0 }
    T '0b 准备临时故障卷' ($rp.Code -eq 200 -and $faultPid -gt 0) "paperId=$faultPid"

    # =================================================================
    Write-Host "`n=== A. kxm-question 宕机 ===" -ForegroundColor Cyan
    $kp = Kill-Port 9005
    $down = Wait-PortDown 9005 15
    T 'A0 已停 kxm-question(9005)' ($down) "pid=$kp"
    $r = Http 'GET' '/exam/subject/stats' $teacher
    $ok = ($r.Status -in 500, 502, 503, 504) -and $r.Ms -lt 15000 -and ($r.Text -notmatch 'Exception|java\.lang|at com\.')
    T 'A1 题库接口经网关快速报错（5xx/503、无堆栈泄露、不挂死）' $ok "http=$($r.Status) ms=$($r.Ms) len=$($r.Text.Length)"
    $r = Http 'GET' '/exam/paper/1' $teacher
    T 'A2 题库宕机时取卷面 => 503 业务错误「题库服务暂不可用」（不得 200 返回 0 题空卷）' ($r.Status -eq 200 -and $r.Code -eq 503 -and $r.Msg -match '题库服务') "http=$($r.Status) code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'POST' '/exam/paper' $teacher (@{ examinationName = '故障卷-不建'; randomCount = 1 } | ConvertTo-Json -Compress)
    T 'A3 题库宕机时随机组卷 => 503「题库服务暂不可用」（不得误报"没有单选题"）' ($r.Status -eq 200 -and $r.Code -eq 503 -and $r.Msg -match '题库服务') "code=$($r.Code) msg=$($r.Msg)"
    $before = Sql 'kxm_exam' "SELECT COUNT(*) FROM exam_examination_record WHERE user_id=5 AND examination_id=$faultPid"
    $r = Http 'POST' "/exam/answer/start/$faultPid" $student
    $after = Sql 'kxm_exam' "SELECT COUNT(*) FROM exam_examination_record WHERE user_id=5 AND examination_id=$faultPid"
    T 'A4 题库宕机时学生开考 => 503「题库服务暂不可用」' ($r.Status -eq 200 -and $r.Code -eq 503 -and $r.Msg -match '题库服务') "http=$($r.Status) code=$($r.Code) msg=$($r.Msg)"
    T 'A4b 开考失败不得留下脏作答记录（事务回滚）' ("$before".Trim() -eq "$after".Trim()) "before=$("$before".Trim()) after=$("$after".Trim())"
    $r = Http 'GET' '/ai/health' ''
    T 'A5 题库宕机不影响 AI 服务' ($r.Code -eq 200 -or $r.Status -eq 200) "http=$($r.Status) code=$($r.Code)"
    $up = Start-Svc 'kxm-question' 9005
    T 'A6 重启 kxm-question 成功' $up ''
    Start-Sleep -Seconds 2
    $r = Http 'GET' '/exam/subject/stats' $teacher
    $r2 = Http 'GET' '/exam/paper/1' $teacher
    T 'A7 恢复后题库与卷面正常（5 题）' ($r.Code -eq 200 -and $r2.Code -eq 200 -and $r2.Json.data.questionCount -eq 5) "single=$($r.Json.data.single) qc=$($r2.Json.data.questionCount)"

    # =================================================================
    Write-Host "`n=== B. kxm-exam 宕机 ===" -ForegroundColor Cyan
    $kp = Kill-Port 9004
    $down = Wait-PortDown 9004 15
    T 'B0 已停 kxm-exam(9004)' ($down) "pid=$kp"
    $r = Http 'GET' '/exam/paper/page?pageNum=1&pageSize=5' $teacher
    $ok = ($r.Status -in 500, 502, 503, 504) -and $r.Ms -lt 15000 -and ($r.Text -notmatch 'Exception|java\.lang|at com\.')
    T 'B1 试卷接口经网关快速报错（5xx/503、无堆栈）' $ok "http=$($r.Status) ms=$($r.Ms) len=$($r.Text.Length)"
    $r = Http 'POST' "/exam/answer/start/$faultPid" $student
    T 'B2 exam 宕机时学生开考 => 503「考试服务暂不可用」（不得误报"试卷不存在"）' ($r.Status -eq 200 -and $r.Code -eq 503 -and $r.Msg -match '考试服务') "http=$($r.Status) code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'GET' '/exam/answer/my-records' $student
    T 'B3 exam 宕机时我的成绩仍可用（score 降级显示，不 5xx）' ($r.Status -eq 200 -and $r.Code -eq 200) "http=$($r.Status) code=$($r.Code) msg=$($r.Msg)"
    $r = Http 'GET' '/exam/subject/stats' $teacher
    T 'B4 exam 宕机不影响题库服务' ($r.Status -eq 200 -and $r.Code -eq 200 -and $r.Json.data.single -eq 5) "code=$($r.Code) single=$($r.Json.data.single)"
    $up = Start-Svc 'kxm-exam' 9004
    T 'B5 重启 kxm-exam 成功' $up ''
    Start-Sleep -Seconds 2
    $r = Http 'GET' '/exam/paper/page?pageNum=1&pageSize=5' $teacher
    $r2 = Http 'GET' '/exam/paper/1' $teacher
    T 'B6 恢复后试卷列表与卷面正常' ($r.Code -eq 200 -and $r2.Code -eq 200 -and $r2.Json.data.questionCount -eq 5) "code=$($r.Code) qc=$($r2.Json.data.questionCount)"

    # =================================================================
    Write-Host "`n=== C. kxm-score 宕机 ===" -ForegroundColor Cyan
    $kp = Kill-Port 9006
    $down = Wait-PortDown 9006 15
    T 'C0 已停 kxm-score(9006)' ($down) "pid=$kp"
    $r = Http 'GET' '/exam/answer/my-records' $student
    $ok = ($r.Status -in 500, 502, 503, 504) -and $r.Ms -lt 15000 -and ($r.Text -notmatch 'Exception|java\.lang|at com\.')
    T 'C1 成绩接口经网关快速报错（5xx/503、无堆栈）' $ok "http=$($r.Status) ms=$($r.Ms) len=$($r.Text.Length)"
    $r = Http 'GET' '/exam/paper/1' $teacher
    T 'C2 score 宕机不影响试卷/题库（exam 独立可用）' ($r.Code -eq 200 -and $r.Json.data.questionCount -eq 5) "code=$($r.Code) qc=$($r.Json.data.questionCount)"
    $r = Http 'POST' "/exam/answer/start/$faultPid" $student
    $ok = ($r.Status -in 500, 502, 503, 504) -and $r.Ms -lt 15000 -and ($r.Text -notmatch 'Exception|java\.lang|at com\.')
    T 'C3 作答接口经网关快速报错（5xx/503、无堆栈）' $ok "http=$($r.Status) ms=$($r.Ms)"
    $up = Start-Svc 'kxm-score' 9006
    T 'C4 重启 kxm-score 成功' $up ''
    Start-Sleep -Seconds 2
    $r = Http 'GET' '/exam/answer/my-records' $student
    T 'C5 恢复后我的成绩正常' ($r.Status -eq 200 -and $r.Code -eq 200) "code=$($r.Code)"

    # =================================================================
    Write-Host "`n=== D. Nacos 宕机（VM docker stop nacos）===" -ForegroundColor Cyan
    SshVm 'docker stop nacos' | Out-Null
    $nacosStopped = $true
    $dl = (Get-Date).AddSeconds(20); $downNacos = $false
    while ((Get-Date) -lt $dl) { if (-not (Get-NacosToken)) { $downNacos = $true; break }; Start-Sleep -Milliseconds 800 }
    T 'D0 Nacos 已停（登录接口不可用）' ($downNacos) ''
    $r = Http 'GET' '/exam/paper/page?pageNum=1&pageSize=5' $teacher
    T 'D1 Nacos 刚停：网关仍可用缓存实例路由（200）' ($r.Status -eq 200 -and $r.Code -eq 200) "http=$($r.Status) code=$($r.Code) ms=$($r.Ms)"
    $r = Http 'POST' '/auth/login' '' (@{ username = 'admin'; password = 'admin123' } | ConvertTo-Json -Compress)
    T 'D2 Nacos 宕机期间登录仍 200（auth 不依赖 Nacos 在线）' ($r.Status -eq 200 -and $r.Code -eq 200) "http=$($r.Status) code=$($r.Code)"
    $h = Http 'GET' '/exam/whoami' $teacher
    Write-Host '  ... 等待 42s 让网关实例缓存过期 ...' -ForegroundColor DarkGray
    Start-Sleep -Seconds 42
    $r = Http 'GET' '/exam/subject/stats' $teacher 20
    T 'D3 实例缓存过期后：网关降级用旧缓存（200）或 503，不得 500 堆栈' (($r.Status -eq 200 -and $r.Code -eq 200) -or $r.Status -eq 503) "http=$($r.Status) code=$($r.Code) ms=$($r.Ms)"
    try {
        $dp = Invoke-RestMethod 'http://127.0.0.1:9004/exam/ping' -TimeoutSec 4
        $dup = ($dp.code -eq 200 -and $dp.data.status -eq 'UP')
    } catch { $dup = $false }
    T 'D4 已运行服务本身不受 Nacos 宕机影响（exam 直连 /exam/ping 仍 200）' $dup ''
    SshVm 'docker start nacos' | Out-Null
    $nacosStopped = $false
    $upNacos = Wait-NacosUp 120
    T 'D5 docker start nacos 后服务端恢复' $upNacos ''
    if ($upNacos) {
        $tk = Get-NacosToken
        $svcs = @(@('kxm-auth', 9001), @('kxm-system', 9002), @('kxm-course', 9003), @('kxm-exam', 9004), @('kxm-question', 9005), @('kxm-score', 9006), @('kxm-gateway', 8899))
        $dl = (Get-Date).AddSeconds(75)
        $missing = @($svcs | ForEach-Object { $_[0] })
        while ((Get-Date) -lt $dl) {
            $missing = @()
            foreach ($s in $svcs) {
                $cnt = Nacos-HealthyCount $s[0] $tk
                if ($cnt -lt 1) { $missing += $s[0] }
            }
            if ($missing.Count -eq 0) { break }
            Start-Sleep -Seconds 3
        }
        if ($missing.Count -gt 0) {
            Write-Host ("  实例未自动重新注册: " + ($missing -join ',')) -ForegroundColor Yellow
            foreach ($s in $svcs) {
                if ($missing -contains $s[0]) { Start-Svc $s[0] $s[1] 120 | Out-Null }
            }
            Start-Sleep -Seconds 8
        }
        $notOk = @()
        foreach ($s in $svcs) {
            $cnt = Nacos-HealthyCount $s[0] $tk
            if ($cnt -lt 1) { $notOk += "$($s[0])=$cnt" }
        }
        T 'D6 Nacos 恢复后 7 个服务实例全部健康在册' ($notOk.Count -eq 0) ($(if ($notOk.Count -eq 0) { '7/7' } else { $notOk -join ' ' }))
    } else {
        T 'D6 Nacos 恢复后 7 个服务实例全部健康在册' $false 'Nacos 未恢复'
    }
    Start-Sleep -Seconds 2
    $r = Http 'GET' '/exam/paper/page?pageNum=1&pageSize=5' $teacher 30
    T 'D7 Nacos 恢复后业务经网关正常' ($r.Status -eq 200 -and $r.Code -eq 200) "http=$($r.Status) code=$($r.Code)"

    # =================================================================
    Write-Host "`n=== E. MySQL 宕机 ===" -ForegroundColor Cyan
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = New-Object Security.Principal.WindowsPrincipal($id)
    $elevated = $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $elevated) {
        Skip 'E MySQL 停机注入' '当前进程非管理员（elevated=False），无权 Stop-Service MySQL，跳过以免无法拉起；人工验证步骤见验收文档'
    } else {
        Skip 'E MySQL 停机注入' '管理员权限下可按验收文档手工执行（本轮未自动执行，避免影响其他进程）'
    }
} finally {
    Write-Host "`n=== 兜底恢复 ===" -ForegroundColor Cyan
    Cleanup-TempPaper $faultPid
    foreach ($s in @(@('kxm-auth', 9001), @('kxm-system', 9002), @('kxm-course', 9003), @('kxm-question', 9005), @('kxm-exam', 9004), @('kxm-score', 9006), @('kxm-gateway', 8899))) {
        if (-not (Port-Listening $s[1])) { Start-Svc $s[0] $s[1] 120 | Out-Null }
    }
    if ($nacosStopped) { SshVm 'docker start nacos' | Out-Null }
    $st = (SshVm "docker ps --format '{{.Names}} {{.Status}}'")
    if ($st -notmatch 'nacos\s+Up') { SshVm 'docker start nacos' | Out-Null }
    Wait-NacosUp 60 | Out-Null
    $left = Sql 'kxm_exam' "SELECT COUNT(*) FROM exam_examination WHERE examination_name LIKE '故障卷-%'"
    Write-Host ("恢复完成。残留故障卷=" + "$left".Trim()) -ForegroundColor Cyan
}

Write-Host "`n==================================================" -ForegroundColor Cyan
Write-Host ("P0-5 故障注入结果: PASS={0} FAIL={1} SKIP={2}" -f $pass, $fail, $skip) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { exit 1 } else { exit 0 }