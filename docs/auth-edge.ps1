# P0-1 认证异常路径自检（红灯先行）
# 覆盖：登录异常 / 冻结账号 / token 异常 / /auth/me / /auth/logout / 验证码 / 伪造头
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File docs\auth-edge.ps1
$ErrorActionPreference = 'Stop'
$gw = 'http://127.0.0.1:8899/api'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$jwtSecret = 'kexiaomiao-dev-secret-key-please-change-in-prod-2026'
$utf8NoBom = New-Object Text.UTF8Encoding $false
$pass = 0; $fail = 0

function T([string]$name, [bool]$ok, [string]$detail = '') {
    if ($ok) {
        Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green
        $script:pass++
    } else {
        Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red
        $script:fail++
    }
}

function Http([string]$method, [string]$path, [string]$token = '', [string]$body = $null,
              [string]$contentType = 'application/json', [hashtable]$headers = @{}, [string]$rawAuth = '') {
    $out = [IO.Path]::GetTempFileName(); $in = $null
    try {
        $a = @('-s', '-o', $out, '-w', '%{http_code}', '-X', $method, "$gw$path")
        if ($rawAuth) { $a += @('-H', "Authorization: $rawAuth") }
        elseif ($token) { $a += @('-H', "Authorization: Bearer $token") }
        if ($headers) { foreach ($k in $headers.Keys) { $a += @('-H', ("{0}: {1}" -f $k, $headers[$k])) } }
        if ($null -ne $body) {
            $in = [IO.Path]::GetTempFileName()
            [IO.File]::WriteAllText($in, $body, $utf8NoBom)
            $a += @('-H', ("Content-Type: {0}" -f $contentType), '--data-binary', "@$in")
        }
        $code = & curl.exe @a
        $txt = ''
        if (Test-Path $out) { $txt = [IO.File]::ReadAllText($out, [Text.Encoding]::UTF8) }
        $obj = $null
        try { if ($txt) { $obj = $txt | ConvertFrom-Json } } catch { }
        $pcode = $null; $pmsg = ''
        if ($null -ne $obj) { if ($obj.PSObject.Properties['code']) { $pcode = [int]$obj.code }; if ($obj.PSObject.Properties['msg']) { $pmsg = [string]$obj.msg } }
        return [pscustomobject]@{ Status = [int]$code; Text = $txt; Json = $obj; Code = $pcode; Msg = $pmsg }
    } finally {
        Remove-Item $out -Force -ErrorAction SilentlyContinue
        if ($in) { Remove-Item $in -Force -ErrorAction SilentlyContinue }
    }
}

function LoginBody([string]$u, [string]$p) { return (@{ username = $u; password = $p } | ConvertTo-Json -Compress) }
function LoginToken([string]$u, [string]$p) {
    $r = Http 'POST' '/auth/login' '' (LoginBody $u $p)
    if ($r.Json -and $r.Json.data) { return [string]$r.Json.data.token }
    return ''
}

function B64Url([byte[]]$b) { return ([Convert]::ToBase64String($b)).TrimEnd('=').Replace('+', '-').Replace('/', '_') }
function NewJwt([hashtable]$payload, [string]$secret) {
    $h = B64Url ([Text.Encoding]::UTF8.GetBytes('{"alg":"HS256","typ":"JWT"}'))
    $p = B64Url ([Text.Encoding]::UTF8.GetBytes(($payload | ConvertTo-Json -Compress)))
    $hmac = New-Object Security.Cryptography.HMACSHA256 (,[Text.Encoding]::UTF8.GetBytes($secret))
    $sig = B64Url ($hmac.ComputeHash([Text.Encoding]::UTF8.GetBytes("$h.$p")))
    return "$h.$p.$sig"
}

function Mysql([string]$sql) {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { return (& $mysql -uroot -p12345 -D kxm_system --default-character-set=utf8mb4 -N -B -e $sql 2>$null) }
    finally { $ErrorActionPreference = $old }
}

function RedisCmd([string[]]$parts) {
    $cl = New-Object Net.Sockets.TcpClient('127.0.0.1', 6379)
    $s = $cl.GetStream(); $s.ReadTimeout = 3000
    $ms = New-Object IO.MemoryStream
    $w = New-Object IO.StreamWriter($ms, $utf8NoBom)
    $w.Write("*$($parts.Count)`r`n")
    foreach ($p in $parts) { $w.Write("`$$([Text.Encoding]::UTF8.GetByteCount($p))`r`n$p`r`n") }
    $w.Flush()
    $bytes = $ms.ToArray(); $s.Write($bytes, 0, $bytes.Length); $s.Flush()
    Start-Sleep -Milliseconds 120
    $buf = New-Object byte[] 65536
    $n = $s.Read($buf, 0, $buf.Length)
    $cl.Close()
    return [Text.Encoding]::UTF8.GetString($buf, 0, $n)
}

$now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$adminTok = LoginToken 'admin' 'admin123'
$studentTok = LoginToken 'student' 'student123'
if (-not $adminTok -or -not $studentTok) { Write-Host '前置失败：三角色登录不通，先确认服务在跑' -ForegroundColor Red; exit 2 }

# =====================================================================
Write-Host "`n=== 1. 登录异常路径（经网关）===" -ForegroundColor Cyan
$r = Http 'POST' '/auth/login' '' (LoginBody 'admin' 'wrong-password')
T '1 错误密码 -> 401 账号或密码错误' ($r.Code -eq 401 -and $r.Msg -eq '账号或密码错误') "http=$($r.Status) code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' (LoginBody 'no_such_user_xyz' 'whatever')
T '2 不存在用户 -> 同一错误文案(不泄露存在性)' ($r.Code -eq 401 -and $r.Msg -eq '账号或密码错误') "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' (LoginBody '' 'admin123')
T '3 空用户名 -> 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' (LoginBody 'admin' '')
T '4 空密码 -> 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' (LoginBody '   ' 'admin123')
T '5 空白用户名 -> 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' '{}'
T '6 缺字段 {} -> 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' '{bad json'
T '7 畸形 JSON -> 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' '' 'application/json'
T '8 空请求体 -> 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' 'username=admin&password=admin123' 'text/plain'
T '9 Content-Type 不支持 -> 415(非 500)' ($r.Code -eq 415) "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'GET' '/auth/login'
T '10 GET 调登录(方法不支持) -> 405(非 500)' ($r.Code -eq 405) "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' (LoginBody ' admin ' 'admin123')
$spacedTok = ''
if ($r.Json -and $r.Json.data) { $spacedTok = [string]$r.Json.data.token }
T '11 用户名前后空格 -> 可登录' ($r.Code -eq 200 -and $spacedTok.Length -gt 20) "code=$($r.Code)"

$longName = 'a' * 5000
$r = Http 'POST' '/auth/login' '' (LoginBody $longName 'admin123')
T '12 超长用户名(5000) -> 401(非 500)' ($r.Code -eq 401) "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' (LoginBody "' OR '1'='1" 'x')
T '13 SQL 注入用户名 -> 401' ($r.Code -eq 401) "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' (LoginBody 'admin' 'admin123')
T '14 登录响应不泄露 credential/password' ($r.Code -eq 200 -and $r.Text -notmatch 'credential|password') "leak=$($r.Text -match 'credential|password')"

$adminTok2 = [string]$r.Json.data.token
T '15 二次登录得到新 token（jti 不同）' ($adminTok2 -ne $adminTok -and $adminTok2.Length -gt 20) "same=$($adminTok2 -eq $adminTok)"

$r = Http 'GET' '/auth/me' $adminTok
T '15b 旧 token 在二次登录后仍有效(允许多端)' ($r.Code -eq 200) "code=$($r.Code)"

# =====================================================================
Write-Host "`n=== 2. 冻结账号 ===" -ForegroundColor Cyan
$frozenUid = ''
try {
    $sql = "SET @uid=0; INSERT INTO sys_user(name,status,creator,operator,tenant_code) VALUES('边界冻结用户',1,'test','test','gitee'); SET @uid=LAST_INSERT_ID(); INSERT INTO sys_user_auths(user_id,identity_type,identifier,credential,creator,operator,tenant_code) SELECT @uid,1,'edge_frozen',credential,'test','test','gitee' FROM sys_user_auths WHERE identifier='admin' LIMIT 1; SELECT @uid AS uid;"
    $out = Mysql $sql
    $frozenUid = (($out | Where-Object { $_ -match '^\d+$' }) | Select-Object -Last 1)
    if (-not $frozenUid) { throw "造冻结用户失败: $out" }

    $r = Http 'POST' '/auth/login' '' (LoginBody 'edge_frozen' 'admin123')
    T '16 冻结账号正确密码 -> 403 含冻结' ($r.Code -eq 403 -and $r.Msg -match '冻结') "code=$($r.Code) msg=$($r.Msg)"

    $r = Http 'POST' '/auth/login' '' (LoginBody 'edge_frozen' 'badpass')
    T '17 冻结账号错误密码 -> 401 不泄露冻结状态' ($r.Code -eq 401 -and $r.Msg -eq '账号或密码错误') "code=$($r.Code) msg=$($r.Msg)"

    Mysql "UPDATE sys_user SET status=0 WHERE id=$frozenUid;" | Out-Null
    $r = Http 'POST' '/auth/login' '' (LoginBody 'edge_frozen' 'admin123')
    T '18 解冻后(status=0) -> 可登录' ($r.Code -eq 200) "code=$($r.Code)"
} finally {
    if ($frozenUid) {
        Mysql "DELETE FROM sys_user_auths WHERE user_id=$frozenUid; DELETE FROM sys_user WHERE id=$frozenUid;" | Out-Null
    }
}

# =====================================================================
Write-Host "`n=== 3. token 异常 ===" -ForegroundColor Cyan
$r = Http 'GET' '/auth/me'
T '20 无 Authorization -> HTTP 401' ($r.Status -eq 401 -and $r.Code -eq 401) "http=$($r.Status) code=$($r.Code)"

$r = Http 'GET' '/auth/me' '' $null 'application/json' @{} 'Bearer'
T '21 空 Bearer -> HTTP 401' ($r.Status -eq 401) "http=$($r.Status) msg=$($r.Msg)"

$r = Http 'GET' '/auth/me' '' $null 'application/json' @{} 'Basic YWRtaW46YWRtaW4='
T '22 Basic 认证头 -> HTTP 401' ($r.Status -eq 401) "http=$($r.Status)"

$last = $adminTok.Substring($adminTok.Length - 1)
$tampered = $adminTok.Substring(0, $adminTok.Length - 1) + $(if ($last -eq 'A') { 'B' } else { 'A' })
$r = Http 'GET' '/auth/me' $tampered
T '23 篡改签名 token -> 401 且提示无效' ($r.Status -eq 401 -and $r.Code -eq 401 -and $r.Msg -match '无效') "http=$($r.Status) msg=$($r.Msg)"

$r = Http 'GET' '/auth/me' 'not.a.jwt'
T '24 畸形 token -> 401' ($r.Status -eq 401 -and $r.Code -eq 401) "http=$($r.Status) msg=$($r.Msg)"

$expired = NewJwt @{ iss = 'kxm-auth'; sub = '1'; uid = 1; uname = 'admin'; name = '管理员'; tenant = 'gitee'; roles = @('role_admin'); jti = [guid]::NewGuid().ToString(); iat = ($now - 7200); exp = ($now - 3600) } $jwtSecret
$r = Http 'GET' '/auth/me' $expired
T '25 过期 token -> 401 且提示过期' ($r.Status -eq 401 -and $r.Msg -match '过期') "http=$($r.Status) msg=$($r.Msg)"

$wrongKey = NewJwt @{ iss = 'kxm-auth'; sub = '1'; uid = 1; uname = 'admin'; name = '管理员'; tenant = 'gitee'; roles = @('role_admin'); jti = [guid]::NewGuid().ToString(); iat = $now; exp = ($now + 3600) } 'another-secret-key-that-is-long-enough-for-hs256-2026'
$r = Http 'GET' '/auth/me' $wrongKey
T '26 错误密钥签名 -> 401' ($r.Status -eq 401 -and $r.Code -eq 401) "http=$($r.Status) msg=$($r.Msg)"

$noUid = NewJwt @{ iss = 'kxm-auth'; sub = 'x'; uname = 'admin'; name = '管理员'; tenant = 'gitee'; roles = @('role_admin'); jti = [guid]::NewGuid().ToString(); iat = $now; exp = ($now + 3600) } $jwtSecret
$r = Http 'GET' '/auth/me' $noUid
T '27 合法签名但缺 uid -> 401(不能 500)' ($r.Status -eq 401) "http=$($r.Status) code=$($r.Code) msg=$($r.Msg)"

$noRoles = NewJwt @{ iss = 'kxm-auth'; sub = '1'; uid = 1; uname = 'admin'; name = '管理员'; tenant = 'gitee'; jti = [guid]::NewGuid().ToString(); iat = $now; exp = ($now + 3600) } $jwtSecret
$r = Http 'GET' '/exam/subject/stats' $noRoles
T '28 合法签名但无角色 -> 受保护接口 403(默认拒绝)' ($r.Status -eq 200 -and $r.Code -eq 403) "http=$($r.Status) code=$($r.Code) msg=$($r.Msg)"

$ghost = NewJwt @{ iss = 'kxm-auth'; sub = '999999'; uid = 999999; uname = 'ghost'; name = '幽灵'; tenant = 'gitee'; roles = @('role_admin'); jti = [guid]::NewGuid().ToString(); iat = $now; exp = ($now + 3600) } $jwtSecret
$r = Http 'GET' '/auth/me' $ghost
T '29 token 指向不存在用户 -> 401(非 500)' ($r.Code -eq 401) "http=$($r.Status) code=$($r.Code) msg=$($r.Msg)"

# =====================================================================
Write-Host "`n=== 4. /auth/me 与 /auth/logout ===" -ForegroundColor Cyan
$r = Http 'GET' '/auth/me' $adminTok
T '30 admin /auth/me 带 id/username/name' ($r.Code -eq 200 -and $r.Json.data.id -eq 1 -and $r.Json.data.username -eq 'admin' -and $r.Json.data.name) "id=$($r.Json.data.id) username=$($r.Json.data.username) name=$($r.Json.data.name)"

$r = Http 'GET' '/auth/me' $studentTok
T '31 student /auth/me' ($r.Code -eq 200 -and $r.Json.data.id -eq 5 -and $r.Json.data.username -eq 'student') "id=$($r.Json.data.id) username=$($r.Json.data.username)"

$r = Http 'GET' '/auth/me' $studentTok $null 'application/json' @{ 'X-User-Id' = '1'; 'X-Roles' = 'role_admin'; 'X-Username' = 'admin' }
T '33 student token + 伪造 X-User-Id/X-Roles -> 仍识别为 student' ($r.Code -eq 200 -and $r.Json.data.id -eq 5) "id=$($r.Json.data.id)"

$r = Http 'GET' '/exam/subject/stats' $studentTok $null 'application/json' @{ 'X-User-Id' = '1'; 'X-Roles' = 'role_admin' }
T '33b student token + 伪造角色调题库统计 -> 403' ($r.Code -eq 403) "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/logout'
T '36 无 token logout -> HTTP 401' ($r.Status -eq 401) "http=$($r.Status)"

$t3 = LoginToken 'admin' 'admin123'
$r = Http 'GET' '/auth/me' $t3
T '34a 新 token 登出前可用' ($r.Code -eq 200) "code=$($r.Code)"
$r = Http 'POST' '/auth/logout' $t3
T '34b logout -> 200' ($r.Code -eq 200) "code=$($r.Code)"
$r = Http 'GET' '/auth/me' $t3
T '34c 登出后旧 token 再访问 -> HTTP 401' ($r.Status -eq 401 -and $r.Code -eq 401) "http=$($r.Status) code=$($r.Code) msg=$($r.Msg)"
$r = Http 'GET' '/auth/me' $adminTok
T '34d 登出不影响其他已签发 token' ($r.Code -eq 200) "code=$($r.Code)"
$t4 = LoginToken 'admin' 'admin123'
$r = Http 'GET' '/auth/me' $t4
T '35 登出后重新登录新 token 可用' ($r.Code -eq 200) "code=$($r.Code)"

# =====================================================================
Write-Host "`n=== 5. 图形验证码 ===" -ForegroundColor Cyan
$r = Http 'GET' '/auth/captcha'
$ck = ''; $img = ''
if ($r.Json -and $r.Json.data) { $ck = [string]$r.Json.data.captchaKey; $img = [string]$r.Json.data.image }
$pngOk = $false
if ($img -match '^data:image/png;base64,(.+)$') {
    try {
        $bytes = [Convert]::FromBase64String($Matches[1])
        $pngOk = ($bytes.Length -gt 100 -and $bytes[0] -eq 0x89 -and $bytes[1] -eq 0x50 -and $bytes[2] -eq 0x4E -and $bytes[3] -eq 0x47)
    } catch { }
}
T '37 captcha 返回 captchaKey + 合法 PNG base64' ($r.Code -eq 200 -and $ck.Length -ge 8 -and $pngOk) "code=$($r.Code) keyLen=$($ck.Length) png=$pngOk"

$r2 = Http 'GET' '/auth/captcha'
$ck2 = ''
if ($r2.Json -and $r2.Json.data) { $ck2 = [string]$r2.Json.data.captchaKey }
T '38 两次 captcha 的 key 不同' ($ck2.Length -ge 8 -and $ck2 -ne $ck) "k1=$ck k2=$ck2"

# 说明：验证码是一次性的（校验即删），所以必须"先读码 -> 再校验"，不能拿已被消费的 key 查 TTL
$raw = RedisCmd @('TTL', "kxm:captcha:$ck")
$ttl = 0
if ($raw -match ':(-?\d+)') { $ttl = [int]$Matches[1] }
T '43 验证码写入 Redis 且 TTL 在 1..120 秒' ($ttl -gt 0 -and $ttl -le 120) "ttl=$ttl raw=$($raw.Trim())"

$raw = RedisCmd @('GET', "kxm:captcha:$ck")
$codeVal = ''
if ($raw -match "\r\n(.+?)\r\n") { $codeVal = $Matches[1].Trim('"') }
T '41a Redis 里能取到验证码(仅测试读取)' ($codeVal.Length -eq 4) "code=$codeVal"

$r = Http 'POST' '/auth/login' '' (@{ username = 'admin'; password = 'admin123'; captcha = $codeVal.ToLower(); captchaKey = $ck } | ConvertTo-Json -Compress)
T '41b 正确验证码(忽略大小写) -> 登录成功' ($r.Code -eq 200) "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' (@{ username = 'admin'; password = 'admin123'; captcha = $codeVal; captchaKey = $ck } | ConvertTo-Json -Compress)
T '42 同一验证码复用 -> 400(一次性)' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"

$r3 = Http 'GET' '/auth/captcha'
$ck3 = ''
if ($r3.Json -and $r3.Json.data) { $ck3 = [string]$r3.Json.data.captchaKey }
$r = Http 'POST' '/auth/login' '' (@{ username = 'admin'; password = 'admin123'; captcha = 'ZZZZ'; captchaKey = $ck3 } | ConvertTo-Json -Compress)
T '39 带 key + 错误验证码 -> 400 含验证码' ($r.Code -eq 400 -and $r.Msg -match '验证码') "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' (@{ username = 'admin'; password = 'admin123'; captcha = 'ABCD'; captchaKey = 'no-such-key-123' } | ConvertTo-Json -Compress)
T '40 不存在的 captchaKey -> 400' ($r.Code -eq 400 -and $r.Msg -match '验证码') "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' (@{ username = 'admin'; password = 'admin123'; captchaKey = $ck2 } | ConvertTo-Json -Compress)
T '42b 只传 captchaKey 不传 captcha -> 400' ($r.Code -eq 400) "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'POST' '/auth/login' '' (@{ username = 'editor'; password = 'admin123'; captcha = 'ABCD'; captchaKey = $ck3 } | ConvertTo-Json -Compress)
T '39b 验证码错误优先于账号密码校验(不暴露账号状态)' ($r.Code -eq 400 -and $r.Msg -match '验证码') "code=$($r.Code) msg=$($r.Msg)"

$r = Http 'GET' '/auth/no-such-endpoint' $adminTok
T '44 不存在的接口 -> 404(非 500)' ($r.Code -eq 404 -or $r.Status -eq 404) "http=$($r.Status) code=$($r.Code) msg=$($r.Msg)"

# =====================================================================
Write-Host "`n=== 6. 统一异常码 / 旧式无 jti token / 验证码强制开关 ===" -ForegroundColor Cyan
$oldStyle = NewJwt @{ iss = 'kxm-auth'; sub = '5'; uid = 5; uname = 'student'; name = '李同学'; tenant = 'gitee'; roles = @('role_student'); iat = $now; exp = ($now + 3600) } $jwtSecret
$r = Http 'GET' '/auth/me' $oldStyle
T '45a 旧式无 jti token 登出前可用' ($r.Code -eq 200 -and $r.Json.data.id -eq 5) "code=$($r.Code)"
$r = Http 'POST' '/auth/logout' $oldStyle
T '45b 旧式 token logout -> 200' ($r.Code -eq 200) "code=$($r.Code)"
$r = Http 'GET' '/auth/me' $oldStyle
T '45c 旧式无 jti token 登出后也失效(按 token 哈希拉黑)' ($r.Status -eq 401) "http=$($r.Status) msg=$($r.Msg)"

$r = Http 'GET' '/exam/paper/999999' $adminTok
T '46 业务规则失败统一 code=1000(不再伪装 500)' ($r.Code -eq 1000 -and $r.Msg -match '不存在') "code=$($r.Code) msg=$($r.Msg)"

$nacosBase = 'http://192.168.100.128:8848/nacos/v1/cs/configs'
$nac = Invoke-RestMethod -Method Post -Uri 'http://192.168.100.128:8848/nacos/v1/auth/login' -Body @{ username = 'nacos'; password = 'nacos' } -TimeoutSec 10
$at = $nac.accessToken
$origCfg = [string](Invoke-RestMethod -Uri "${nacosBase}?dataId=kxm-common.yaml&group=DEFAULT_GROUP&tenant=public&accessToken=$at" -TimeoutSec 10)
function PublishCommon([string]$content) {
    Invoke-RestMethod -Method Post -Uri $nacosBase -Body @{ dataId = 'kxm-common.yaml'; group = 'DEFAULT_GROUP'; tenant = 'public'; type = 'yaml'; content = $content; accessToken = $at } -TimeoutSec 10 | Out-Null
}
# 轮询等待热更新生效：mode=need-captcha 等到出现"请输入验证码"；mode=open 等到恢复 200
function WaitLoginUntil([string]$mode, [int]$maxSec) {
    $deadline = (Get-Date).AddSeconds($maxSec)
    $res = $null
    while ((Get-Date) -lt $deadline) {
        $res = Http 'POST' '/auth/login' '' (LoginBody 'admin' 'admin123')
        if ($mode -eq 'need-captcha' -and $res.Code -eq 400 -and $res.Msg -match '请输入验证码') { return $res }
        if ($mode -eq 'open' -and $res.Code -eq 200) { return $res }
        Start-Sleep -Milliseconds 500
    }
    return $res
}
try {
    $baseCfg = $origCfg -replace '(?m)^\s*captcha-enabled:.*\r?\n?', ''
    $onCfg = $baseCfg -replace '(?m)^(\s*ai-enabled:.*)$', "`$1`n    captcha-enabled: true"
    if ($onCfg -notmatch 'captcha-enabled:\s*true') { $onCfg = $baseCfg.TrimEnd() + "`n    captcha-enabled: true`n" }
    PublishCommon $onCfg
    $x = WaitLoginUntil 'need-captcha' 25
    T '47a Nacos 打开 captcha-enabled=true -> 不带验证码登录被拒 400' ($x.Code -eq 400 -and $x.Msg -match '请输入验证码') "code=$($x.Code) msg=$($x.Msg)"

    $rc = Http 'GET' '/auth/captcha'
    $k = [string]$rc.Json.data.captchaKey
    $rawc = RedisCmd @('GET', "kxm:captcha:$k")
    $cv = ''
    if ($rawc -match "\r\n(.+?)\r\n") { $cv = $Matches[1].Trim('"') }
    $x = Http 'POST' '/auth/login' '' (@{ username = 'admin'; password = 'admin123'; captcha = $cv; captchaKey = $k } | ConvertTo-Json -Compress)
    T '47b 强制模式下带正确验证码 -> 登录成功' ($x.Code -eq 200) "code=$($x.Code) msg=$($x.Msg)"
} finally {
    PublishCommon $origCfg
}
$x = WaitLoginUntil 'open' 25
T '47c 恢复 Nacos 配置(false) -> 不带验证码登录恢复可用' ($x.Code -eq 200) "code=$($x.Code) msg=$($x.Msg)"

Write-Host ("`n===== 合计: PASS={0} FAIL={1} =====" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { exit 1 } else { exit 0 }