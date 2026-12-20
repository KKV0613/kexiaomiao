# P0-6 网关路由隔离与边界（红灯先行）
# 覆盖：inner 内部接口不可达 / 路径穿越与编码绕过 / 未知路由 / actuator 暴露 / CORS 预检与来源白名单 / 合法 token 下伪造头
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File docs\gateway-isolation.ps1
$ErrorActionPreference = 'Stop'
$base = 'http://127.0.0.1:8899'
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

# $rawPath=$true 时用 --path-as-is 保留 .. %2e 等原始路径；否则不转义
function Http([string]$method, [string]$path, [string]$token = '', [string]$body = $null,
              [string[]]$extraHeaders = @(), [bool]$rawPath = $false) {
    $out = [IO.Path]::GetTempFileName(); $hdr = [IO.Path]::GetTempFileName(); $in = $null
    try {
        $a = @('-s', '-o', $out, '-D', $hdr, '-w', '%{http_code}', '-X', $method)
        if ($rawPath) { $a += '--path-as-is' }
        $a += "$base$path"
        if ($token) { $a += @('-H', "Authorization: Bearer $token") }
        foreach ($h in $extraHeaders) { if ($h) { $a += @('-H', $h) } }
        if ($null -ne $body) {
            $in = [IO.Path]::GetTempFileName()
            [IO.File]::WriteAllText($in, $body, $utf8NoBom)
            $a += @('-H', 'Content-Type: application/json', '--data-binary', "@$in")
        }
        $code = & curl.exe @a
        $txt = ''
        if (Test-Path $out) { $txt = [IO.File]::ReadAllText($out, [Text.Encoding]::UTF8) }
        $head = ''
        if (Test-Path $hdr) { $head = [IO.File]::ReadAllText($hdr, [Text.Encoding]::UTF8) }
        $obj = $null
        try { if ($txt) { $obj = $txt | ConvertFrom-Json } } catch { }
        $pcode = $null; $pmsg = ''
        if ($null -ne $obj) {
            if ($obj.PSObject.Properties['code']) { $pcode = [int]$obj.code }
            if ($obj.PSObject.Properties['msg']) { $pmsg = [string]$obj.msg }
        }
        return [pscustomobject]@{ Status = [int]$code; Text = $txt; Json = $obj; Code = $pcode; Msg = $pmsg; Headers = $head }
    } finally {
        Remove-Item $out -Force -ErrorAction SilentlyContinue
        Remove-Item $hdr -Force -ErrorAction SilentlyContinue
        if ($in) { Remove-Item $in -Force -ErrorAction SilentlyContinue }
    }
}

function LoginToken([string]$u, [string]$p) {
    $r = Http 'POST' '/api/auth/login' '' (@{ username = $u; password = $p } | ConvertTo-Json -Compress)
    if ($r.Json -and $r.Json.data) { return [string]$r.Json.data.token }
    return ''
}

function HeaderValue([string]$head, [string]$name) {
    foreach ($line in ($head -split "`r?`n")) {
        if ($line -match ("(?i)^" + [regex]::Escape($name) + ":\s*(.+?)\s*$")) { return $Matches[1] }
    }
    return ''
}

$admin = LoginToken 'admin' 'admin123'
$student = LoginToken 'student' 'student123'
if (-not $admin -or -not $student) { Write-Host '前置失败：登录不通' -ForegroundColor Red; exit 2 }

# =====================================================================
Write-Host "`n=== A. 内部接口 /inner/** 不得经网关外露 ===" -ForegroundColor Cyan
$innerPaths = @('/api/exam/inner/exam/1', '/api/exam/inner/question/0/1', '/api/exam/subject/inner/question/0/1', '/api/exam/answer/inner/exam/1')
$i = 0
foreach ($p in $innerPaths) {
    $i++
    $r = Http 'GET' $p $admin
    T ("A{0} GET {1} => 404" -f $i, $p) ($r.Status -eq 404 -or $r.Code -eq 404) "http=$($r.Status) code=$($r.Code) len=$($r.Text.Length)"
}
$r = Http 'POST' '/api/exam/inner/exam/batch' $admin '{"ids":[1]}'
T 'A5 POST /api/exam/inner/exam/batch => 404' ($r.Status -eq 404 -or $r.Code -eq 404) "http=$($r.Status) code=$($r.Code)"

# =====================================================================
Write-Host "`n=== B. 路径穿越 / 编码绕过（curl --path-as-is 保留原始路径）===" -ForegroundColor Cyan
function Blocked([string]$name, [string]$method, [string]$path, [string]$token, [string]$body = $null, [string[]]$hdrs = @()) {
    $r = Http $method $path $token $body $hdrs $true
    # 被拦截 = 网关直接 400 拒绝（不再转发到下游）
    $blocked = ($r.Status -eq 400 -and $r.Code -eq 400)
    T $name $blocked ("http={0} code={1} msg={2} len={3}" -f $r.Status, $r.Code, $r.Msg, $r.Text.Length)
}
Blocked 'B1 /api/exam/subject/../inner/exam/1（穿越到 exam inner）' 'GET' '/api/exam/subject/../inner/exam/1' $admin
Blocked 'B2 /api/exam/subject/%2e%2e/inner/exam/1（编码 ..）' 'GET' '/api/exam/subject/%2e%2e/inner/exam/1' $admin
Blocked 'B3 /api/exam/subject/..%2Finner/exam/1（编码斜杠）' 'GET' '/api/exam/subject/..%2Finner/exam/1' $admin
Blocked 'B4 /api/exam/answer/../inner/exam/1（穿越到 exam inner）' 'GET' '/api/exam/answer/../inner/exam/1' $admin
Blocked 'B5 /api/exam/inner/%2e%2e/inner/exam/1' 'GET' '/api/exam/inner/%2e%2e/inner/exam/1' $admin
Blocked 'B6 /api/ai/health/../v1/chat（白名单穿越到对话接口，无 token）' 'POST' '/api/ai/health/../v1/chat' '' '{}'
Blocked 'B7 /api/auth/login/../me（白名单穿越到 me，无 token）' 'GET' '/api/auth/login/../me'
Blocked 'B8 /api/auth/login%2F..%2Fme（编码斜杠 + ..，无 token）' 'GET' '/api/auth/login%2F..%2Fme'
Blocked 'B9 /api/ai/health;x=1（分号参数绕过白名单，无 token）' 'GET' '/api/ai/health;x=1'
$r = Http 'GET' '//api/exam/inner/exam/1' $admin $null @() $true
T 'B10 //api/exam/inner/exam/1（双斜杠）=> 网关直接 404/400 拒绝' ($r.Status -eq 404 -or $r.Status -eq 400) "http=$($r.Status) code=$($r.Code) len=$($r.Text.Length)"

# =====================================================================
Write-Host "`n=== C. 未知路由 / actuator 暴露 ===" -ForegroundColor Cyan
$r = Http 'GET' '/api/unknown/foo' $admin
T 'C1 GET /api/unknown/foo（带 token）=> 404' ($r.Status -eq 404 -or $r.Code -eq 404) "http=$($r.Status) code=$($r.Code)"
$r = Http 'GET' '/api/unknown/foo'
T 'C2 GET /api/unknown/foo（无 token）=> 404（不泄露路由存在性）' ($r.Status -eq 404 -or $r.Code -eq 404) "http=$($r.Status) code=$($r.Code)"
$r = Http 'GET' '/actuator/health'
T 'C3 GET /actuator/health 无需登录 => 200' ($r.Status -eq 200) "http=$($r.Status)"
$r = Http 'GET' '/actuator/gateway/routes'
T 'C4 GET /actuator/gateway/routes 不应对匿名开放（404/401/403）' ($r.Status -eq 404 -or $r.Status -eq 401 -or $r.Status -eq 403) "http=$($r.Status) len=$($r.Text.Length)"
$r = Http 'GET' '/actuator/env'
T 'C5 GET /actuator/env => 404' ($r.Status -eq 404 -or $r.Status -eq 401) "http=$($r.Status)"
$r = Http 'GET' '/'
T 'C6 GET / => 404' ($r.Status -eq 404) "http=$($r.Status)"
$r = Http 'GET' '/actuator'
T 'C7 GET /actuator 链接列表不含 gateway/env 等敏感端点' ($r.Status -eq 200 -and ($r.Text -notmatch '"gateway"') -and ($r.Text -notmatch '"env"')) "http=$($r.Status)"

# =====================================================================
Write-Host "`n=== D. CORS 跨域预检与来源白名单 ===" -ForegroundColor Cyan
$pre = @('Origin: http://127.0.0.1:5173', 'Access-Control-Request-Method: POST', 'Access-Control-Request-Headers: content-type,authorization')
$r = Http 'OPTIONS' '/api/auth/login' '' $null $pre
$acao = HeaderValue $r.Headers 'Access-Control-Allow-Origin'
T 'D1 预检 /api/auth/login（来源 127.0.0.1:5173）=> 200 且放行该来源' ($r.Status -eq 200 -and ($acao -eq 'http://127.0.0.1:5173' -or $acao -eq '*')) "http=$($r.Status) ACAO=$acao"

$pre2 = @('Origin: http://localhost:5173', 'Access-Control-Request-Method: GET', 'Access-Control-Request-Headers: authorization')
$r = Http 'OPTIONS' '/api/exam/paper/page' '' $null $pre2
$acao = HeaderValue $r.Headers 'Access-Control-Allow-Origin'
T 'D2 预检受保护接口（localhost:5173，无需 token）=> 200 且放行该来源' ($r.Status -eq 200 -and ($acao -eq 'http://localhost:5173' -or $acao -eq '*')) "http=$($r.Status) ACAO=$acao"

$preEvil = @('Origin: http://evil.example', 'Access-Control-Request-Method: POST', 'Access-Control-Request-Headers: content-type')
$r = Http 'OPTIONS' '/api/auth/login' '' $null $preEvil
$acao = HeaderValue $r.Headers 'Access-Control-Allow-Origin'
T 'D3 预检来源 http://evil.example => 不得回显 evil 的 ACAO' ($acao -ne 'http://evil.example' -and $acao -ne '*') "http=$($r.Status) ACAO=$acao"

$r = Http 'GET' '/api/auth/me' $student $null @('Origin: http://127.0.0.1:5173')
$acao = HeaderValue $r.Headers 'Access-Control-Allow-Origin'
T 'D4 实际请求（127.0.0.1:5173）=> 200 且带 ACAO' ($r.Status -eq 200 -and $acao -eq 'http://127.0.0.1:5173') "http=$($r.Status) ACAO=$acao"

$r = Http 'GET' '/api/auth/me' $student $null @('Origin: http://evil.example')
$acao = HeaderValue $r.Headers 'Access-Control-Allow-Origin'
T 'D5 实际请求（evil.example）=> 不得回显 evil 的 ACAO' ($acao -ne 'http://evil.example' -and $acao -ne '*') "http=$($r.Status) ACAO=$acao"

$r = Http 'OPTIONS' '/api/exam/subject/page' '' $null @('Origin: http://127.0.0.1:5173', 'Access-Control-Request-Method: GET', 'Access-Control-Request-Headers: authorization')
$acao = HeaderValue $r.Headers 'Access-Control-Allow-Origin'
T 'D6 预检题库接口（非白名单路径，无 token）=> 200 且带 ACAO' ($r.Status -eq 200 -and $acao -eq 'http://127.0.0.1:5173') "http=$($r.Status) ACAO=$acao"

# =====================================================================
Write-Host "`n=== E. 合法 token 下伪造 X-User-* 头必须被剥掉 ===" -ForegroundColor Cyan
$forge = @('X-User-Id: 1', 'X-Roles: role_admin', 'X-Username: admin', 'X-User-Name: 超管', 'X-Tenant: evil')
$r = Http 'GET' '/api/exam/whoami' $student $null $forge
$uid = $null; $roles = ''
if ($r.Json -and $r.Json.data) {
    if ($r.Json.data.PSObject.Properties['userId']) { $uid = $r.Json.data.userId }
    if ($r.Json.data.PSObject.Properties['roles']) { $roles = (@($r.Json.data.roles) -join ',') }
}
T 'E1 学生 token + 伪造 X-User-Id/X-Roles => userId=5 且角色仍只有 role_student' ($uid -eq 5 -and $roles -eq 'role_student') "userId=$uid roles=$roles"

$forgeLower = @('x-user-id: 1', 'x-roles: role_admin', 'x-username: admin')
$r = Http 'GET' '/api/exam/whoami' $student $null $forgeLower
$uid = $null; $roles = ''
if ($r.Json -and $r.Json.data) { $uid = $r.Json.data.userId; $roles = (@($r.Json.data.roles) -join ',') }
T 'E2 小写伪造头 x-user-id/x-roles => 仍为学生身份' ($uid -eq 5 -and $roles -eq 'role_student') "userId=$uid roles=$roles"

$forgeDup = @('X-Roles: role_admin', 'X-Roles: role_student', 'X-User-Id: 1', 'X-User-Id: 5')
$r = Http 'GET' '/api/exam/whoami' $student $null $forgeDup
$uid = $null; $roles = ''
if ($r.Json -and $r.Json.data) { $uid = $r.Json.data.userId; $roles = (@($r.Json.data.roles) -join ',') }
T 'E3 重复伪造头（多值）=> 仍为学生身份' ($uid -eq 5 -and $roles -eq 'role_student') "userId=$uid roles=$roles"

$r = Http 'POST' '/api/ai/v1/rag/search' $student '{}' @('X-Roles: role_admin', 'X-User-Id: 1')
T 'E4 学生 token + 伪造 X-Roles:role_admin 调 AI 写接口 => 仍 403' ($r.Status -eq 403 -or $r.Code -eq 403) "http=$($r.Status) code=$($r.Code)"

$r = Http 'GET' '/api/exam/whoami' $admin $null @('X-User-Id: 5', 'X-Roles: role_student')
$uid = $null; $roles = ''
if ($r.Json -and $r.Json.data) { $uid = $r.Json.data.userId; $roles = (@($r.Json.data.roles) -join ',') }
T 'E5 admin token + 伪造学生头 => 仍是 admin(userId=1, 含 role_admin)' ($uid -eq 1 -and $roles -match 'role_admin') "userId=$uid roles=$roles"

$r = Http 'GET' '/api/auth/captcha' '' $null @('X-User-Id: 1', 'X-Roles: role_admin')
T 'E6 白名单 /api/auth/captcha 带伪造头仍正常发码' ($r.Code -eq 200) "code=$($r.Code)"

$r = Http 'GET' '/api/exam/whoami' '' $null @('X-User-Id: 1', 'X-Roles: role_admin')
T 'E7 无 token + 伪造头 => 401' ($r.Status -eq 401 -or $r.Code -eq 401) "http=$($r.Status) code=$($r.Code)"

Write-Host "`n==================================================" -ForegroundColor Cyan
Write-Host ("P0-6 网关隔离结果: PASS={0} FAIL={1}" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { exit 1 } else { exit 0 }