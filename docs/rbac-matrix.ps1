# P0-2 角色权限矩阵全扫（红灯先行）
# 4 角色 admin / teacher / student / preview x 全部对外接口
# 期望：allow = 放行且服务端未 5xx；allow200 = 业务成功；deny = 403；notfound = 404
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File docs\rbac-matrix.ps1
$ErrorActionPreference = 'Stop'
$gw = 'http://127.0.0.1:8899/api'
$utf8NoBom = New-Object Text.UTF8Encoding $false
$pass = 0; $fail = 0
$roles = @('admin', 'teacher', 'student', 'preview')

function T([string]$name, [bool]$ok, [string]$detail = '') {
    if ($ok) {
        Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green
        $script:pass++
    } else {
        Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red
        $script:fail++
    }
}

function Http([string]$method, [string]$path, [string]$token = '', [string]$body = $null) {
    $out = [IO.Path]::GetTempFileName(); $in = $null
    try {
        $a = @('-s', '-o', $out, '-w', '%{http_code}', '-X', $method, "$gw$path")
        if ($token) { $a += @('-H', "Authorization: Bearer $token") }
        if ($null -ne $body) {
            $in = [IO.Path]::GetTempFileName()
            [IO.File]::WriteAllText($in, $body, $utf8NoBom)
            $a += @('-H', 'Content-Type: application/json', '--data-binary', "@$in")
        }
        $code = & curl.exe @a
        $txt = ''
        if (Test-Path $out) { $txt = [IO.File]::ReadAllText($out, [Text.Encoding]::UTF8) }
        $obj = $null
        try { if ($txt) { $obj = $txt | ConvertFrom-Json } } catch { }
        $pcode = $null; $pmsg = ''
        if ($null -ne $obj) {
            if ($obj.PSObject.Properties['code']) { $pcode = [int]$obj.code }
            if ($obj.PSObject.Properties['msg']) { $pmsg = [string]$obj.msg }
        }
        return [pscustomobject]@{ Status = [int]$code; Text = $txt; Json = $obj; Code = $pcode; Msg = $pmsg }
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

$tok = @{
    admin   = LoginToken 'admin' 'admin123'
    teacher = LoginToken 'teacher' 'teacher123'
    student = LoginToken 'student' 'student123'
    preview = LoginToken 'preview' 'admin123'
}
foreach ($k in $roles) { if (-not $tok[$k]) { Write-Host "前置失败：$k 登录不通，先确认服务在跑" -ForegroundColor Red; exit 2 } }

function Check([string]$label, $r, [string]$expect) {
    $isDeny = ($r.Code -eq 403 -or $r.Status -eq 403)
    $is401 = ($r.Code -eq 401 -or $r.Status -eq 401)
    $is5xx = ($r.Status -ge 500 -or $r.Code -eq 500 -or $r.Code -eq 503)
    switch ($expect) {
        'deny' { $ok = $isDeny }
        'allow200' { $ok = ($r.Code -eq 200 -and $r.Status -eq 200) }
        'notfound' { $ok = ($r.Code -eq 404 -or $r.Status -eq 404) }
        default { $ok = ((-not $isDeny) -and (-not $is401) -and (-not $is5xx)) }
    }
    T $label $ok ("http={0} code={1} msg={2}" -f $r.Status, $r.Code, $r.Msg)
}

# 一次断言 4 个角色：$e 形如 @{admin='allow';teacher='allow';student='deny';preview='deny'}
function Matrix([string]$name, [string]$method, [string]$path, [hashtable]$e, [string]$body = $null) {
    foreach ($role in $roles) {
        $r = Http $method $path $tok[$role] $body
        Check ("$name | $role => $($e[$role])") $r $e[$role]
        $script:last = $r
    }
}

$A = 'allow'; $A2 = 'allow200'; $D = 'deny'

Write-Host "`n=== 1. 认证 / 用户中心 ===" -ForegroundColor Cyan
Matrix '1a GET /auth/me' 'GET' '/auth/me' @{ admin = $A2; teacher = $A2; student = $A2; preview = $A2 }
Matrix '1b GET /system/user/me' 'GET' '/system/user/me' @{ admin = $A2; teacher = $A2; student = $A2; preview = $A2 }
Matrix '1c GET /system/menu/routes' 'GET' '/system/menu/routes' @{ admin = $A2; teacher = $A2; student = $A2; preview = $A2 }
Matrix '1d GET /system/user/1' 'GET' '/system/user/1' @{ admin = $A2; teacher = $A2; student = $D; preview = $D }
Matrix '1e GET /system/role/list' 'GET' '/system/role/list' @{ admin = $A2; teacher = $D; student = $D; preview = $D }
Matrix '1f GET /system/config/demo' 'GET' '/system/config/demo' @{ admin = $A2; teacher = $D; student = $D; preview = $D }

Write-Host "`n=== 2. 课程服务 /course ===" -ForegroundColor Cyan
Matrix '2a GET /course/page' 'GET' '/course/page' @{ admin = $A2; teacher = $A2; student = $A2; preview = $A2 }
Matrix '2b GET /course/1' 'GET' '/course/1' @{ admin = $A2; teacher = $A2; student = $A2; preview = $A2 }
Matrix '2c GET /course/1/chapters' 'GET' '/course/1/chapters' @{ admin = $A2; teacher = $A2; student = $A2; preview = $A2 }
Matrix '2d POST /course (空体，只验权限门)' 'POST' '/course' @{ admin = $A; teacher = $A; student = $D; preview = $D } '{}'

Write-Host "`n=== 3. 题库（question 服务，经 exam 路由）===" -ForegroundColor Cyan
Matrix '3a GET /exam/subject/page' 'GET' '/exam/subject/page?type=0&pageNum=1&pageSize=5' @{ admin = $A2; teacher = $A2; student = $D; preview = $D }
Matrix '3b GET /exam/subject/stats' 'GET' '/exam/subject/stats' @{ admin = $A2; teacher = $A2; student = $D; preview = $D }
Matrix '3c GET /exam/subject/categories' 'GET' '/exam/subject/categories' @{ admin = $A2; teacher = $A2; student = $D; preview = $D }
Matrix '3d POST /exam/subject (空体)' 'POST' '/exam/subject' @{ admin = $A; teacher = $A; student = $D; preview = $D } '{}'
Matrix '3e DELETE /exam/subject/0/999999' 'DELETE' '/exam/subject/0/999999' @{ admin = $A; teacher = $A; student = $D; preview = $D }

Write-Host "`n=== 4. 试卷 /exam/paper ===" -ForegroundColor Cyan
Matrix '4a GET /exam/paper/page' 'GET' '/exam/paper/page?pageNum=1&pageSize=5' @{ admin = $A2; teacher = $A2; student = $A2; preview = $A2 }
Matrix '4b GET /exam/paper/1' 'GET' '/exam/paper/1' @{ admin = $A2; teacher = $A2; student = $A2; preview = $A2 }
Matrix '4c POST /exam/paper (空体)' 'POST' '/exam/paper' @{ admin = $A; teacher = $A; student = $D; preview = $D } '{}'
Matrix '4d POST /exam/paper/999999/publish' 'POST' '/exam/paper/999999/publish' @{ admin = $A; teacher = $A; student = $D; preview = $D }
Matrix '4e DELETE /exam/paper/999999' 'DELETE' '/exam/paper/999999' @{ admin = $A; teacher = $A; student = $D; preview = $D }

# 4f 学生读试卷不得带答案
$r = Http 'GET' '/exam/paper/1' $tok['student']
$leak = 0
if ($r.Json -and $r.Json.data -and $r.Json.data.questions) {
    foreach ($q in $r.Json.data.questions) { if ($null -ne $q.answer -and "$($q.answer)" -ne '') { $leak++ } }
}
T '4f 学生 GET /exam/paper/1 不漏答案' ($r.Code -eq 200 -and $leak -eq 0) "leak=$leak"

Write-Host "`n=== 5. 作答 /exam/answer ===" -ForegroundColor Cyan
Matrix '5a POST /exam/answer/start/999999' 'POST' '/exam/answer/start/999999' @{ admin = $D; teacher = $D; student = $A; preview = $D }
Matrix '5b POST /exam/answer/save (空体)' 'POST' '/exam/answer/save' @{ admin = $D; teacher = $D; student = $A; preview = $D } '{}'
Matrix '5c POST /exam/answer/submit/999999' 'POST' '/exam/answer/submit/999999' @{ admin = $D; teacher = $D; student = $A; preview = $D }
Matrix '5d GET /exam/answer/my-records' 'GET' '/exam/answer/my-records' @{ admin = $A2; teacher = $A2; student = $A2; preview = $A2 }
Matrix '5e GET /exam/answer/stats' 'GET' '/exam/answer/stats' @{ admin = $A2; teacher = $A2; student = $A2; preview = $A2 }
Matrix '5f GET /exam/answer/records' 'GET' '/exam/answer/records?pageNum=1&pageSize=5' @{ admin = $A2; teacher = $A2; student = $D; preview = $D }
Matrix '5g GET /exam/answer/record/23 (学生自己的答卷)' 'GET' '/exam/answer/record/23' @{ admin = $A2; teacher = $A2; student = $A2; preview = $D }
Matrix '5h GET /exam/answer/record/1 (admin 的答卷)' 'GET' '/exam/answer/record/1' @{ admin = $A2; teacher = $A2; student = $D; preview = $D }

Write-Host "`n=== 6. 基础 ping / whoami ===" -ForegroundColor Cyan
Matrix '6a GET /exam/ping' 'GET' '/exam/ping' @{ admin = $A2; teacher = $A2; student = $A2; preview = $A2 }
Matrix '6b GET /exam/whoami' 'GET' '/exam/whoami' @{ admin = $A2; teacher = $A2; student = $A2; preview = $A2 }

Write-Host "`n=== 7. AI 服务（网关二次授权）===" -ForegroundColor Cyan
Matrix '7a POST /ai/v1/rag/search (空体)' 'POST' '/ai/v1/rag/search' @{ admin = $A; teacher = $A; student = $D; preview = $D } '{}'
Matrix '7b POST /ai/v1/embed (空体)' 'POST' '/ai/v1/embed' @{ admin = $A; teacher = $A; student = $D; preview = $D } '{}'
Matrix '7c GET /ai/debug/net' 'GET' '/ai/debug/net' @{ admin = $A; teacher = $A; student = $D; preview = $D }
Matrix '7d POST /ai/v1/qa (空体，学生也要能用)' 'POST' '/ai/v1/qa' @{ admin = $A; teacher = $A; student = $A; preview = $A } '{}'
$r = Http 'GET' '/ai/health'
T '7e GET /ai/health 白名单免登录' ($r.Code -eq 200 -or $r.Status -eq 200) "http=$($r.Status) code=$($r.Code)"

Write-Host "`n=== 8. Inner 内部接口不得经网关外露 ===" -ForegroundColor Cyan
$r = Http 'GET' '/exam/inner/exam/1' $tok['admin']
Check '8a GET /exam/inner/exam/1 => notfound' $r 'notfound'
$r = Http 'GET' '/exam/inner/question/0/1' $tok['admin']
Check '8b GET /exam/inner/question/0/1 => notfound' $r 'notfound'

Write-Host "`n=== 9. 菜单按角色裁剪（/system/menu/routes 内容）===" -ForegroundColor Cyan
function RoutesText([string]$role) { return (Http 'GET' '/system/menu/routes' $tok[$role]).Text }
$ta = RoutesText 'admin'; $tt = RoutesText 'teacher'; $ts = RoutesText 'student'; $tp = RoutesText 'preview'
T '9a admin 菜单含「系统管理」与「题库管理」' (($ta -match '系统管理') -and ($ta -match '题库管理')) ''
T '9b teacher 菜单含「题库管理」、不含「系统管理」' (($tt -match '题库管理') -and ($tt -notmatch '系统管理')) ''
T '9c student 菜单不含「系统管理」「题库管理」' (($ts -notmatch '系统管理') -and ($ts -notmatch '题库管理')) ''
T '9d preview 菜单收敛为只读（含 课程管理/考试管理/成绩管理，不含 系统管理/题库管理/用户管理/角色管理）' `
    (($tp -match '课程管理') -and ($tp -match '考试管理') -and ($tp -match '成绩管理') -and ($tp -notmatch '系统管理') -and ($tp -notmatch '题库管理') -and ($tp -notmatch '用户管理') -and ($tp -notmatch '角色管理')) ''

Write-Host "`n=== 10. 登出后 token 失效（用 preview 新登录的临时 token，不动主 token）===" -ForegroundColor Cyan
$tmp = LoginToken 'preview' 'admin123'
$r = Http 'POST' '/auth/logout' $tmp
T '10a preview 可登出' ($r.Code -eq 200) "code=$($r.Code) msg=$($r.Msg)"
$r = Http 'GET' '/auth/me' $tmp
T '10b 登出后旧 token 401' ($r.Code -eq 401 -or $r.Status -eq 401) "http=$($r.Status) code=$($r.Code)"

Write-Host "`n==================================================" -ForegroundColor Cyan
Write-Host ("P0-2 权限矩阵结果: PASS={0} FAIL={1}" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { exit 1 } else { exit 0 }