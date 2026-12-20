$ErrorActionPreference = 'Continue'
$gw = 'http://127.0.0.1:8899'
$tmp = Join-Path $env:TEMP 'kxm-smoke'
New-Item -ItemType Directory -Force -Path $tmp | Out-Null
$results = @()

function ReadJson($path) {
    if (-not (Test-Path $path)) { return $null }
    $txt = [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8)
    if ([string]::IsNullOrWhiteSpace($txt)) { return $null }
    try { return $txt | ConvertFrom-Json } catch { return $null }
}

function Hit($name, $url, $outFile, $method, $headers, $bodyFile) {
    $codeArgs = @('-s','-o',$outFile,'-w','%{http_code}','--max-time','120')
    if ($method) { $codeArgs += @('-X',$method) }
    if ($headers) { $codeArgs += $headers }
    if ($bodyFile) { $codeArgs += @('-H','Content-Type: application/json; charset=utf-8','--data-binary',"@$bodyFile") }
    $code = & curl.exe @codeArgs $url
    return [int]$code
}

function Add($name, $ok, $detail) {
    $script:results += [pscustomobject]@{ Check = $name; Pass = $ok; Detail = $detail }
}

# 1 gateway health
$c = Hit 'gw' "$gw/actuator/health" "$tmp\gw.json"
$j = ReadJson "$tmp\gw.json"
Add 'gateway health' ($c -eq 200) ("http=$c status=" + $(if($j){$j.status}else{'n/a'}))

# 2 nacos
$c = Hit 'nacos' 'http://192.168.100.128:8848/nacos/v1/ns/operator/metrics' "$tmp\nacos.json"
$j = ReadJson "$tmp\nacos.json"
Add 'nacos up' ($j -and $j.status -eq 'UP') ("http=$c status=" + $(if($j){$j.status}else{'n/a'}))

# 3 login
$body = Join-Path $tmp 'login.json'
[IO.File]::WriteAllText($body, '{"username":"admin","password":"admin123"}', (New-Object Text.UTF8Encoding($false)))
$c = Hit 'l' "$gw/api/auth/login" "$tmp\login_res.json" 'POST' $null $body
$j = ReadJson "$tmp\login_res.json"
$token = if ($j -and $j.data) { $j.data.token } else { $null }
Add 'login admin/admin123' ($c -eq 200 -and $token) ("roles=" + $(if($j -and $j.data){ ($j.data.roles -join ',') }else{'n/a'}))

$auth = @('-H',"Authorization: Bearer $token")

# 4 me
$c = Hit 'me' "$gw/api/system/user/me" "$tmp\me.json" $null $auth
$j = ReadJson "$tmp\me.json"
Add 'system /user/me' ($c -eq 200 -and $j.data.id -eq 1) ("id=" + $(if($j -and $j.data){$j.data.id}else{'n/a'}) + " http=$c")

# 5 menu
$c = Hit 'menu' "$gw/api/system/menu/routes" "$tmp\menu.json" $null $auth
$j = ReadJson "$tmp\menu.json"
$n = if ($j -and $j.data) { @($j.data).Count } else { 0 }
Add 'menu routes' ($c -eq 200 -and $n -gt 0) ("roots=$n http=$c")

# 6 course from mysql
$c = Hit 'course' "$gw/api/course/page?pageNum=1&pageSize=10" "$tmp\course.json" $null $auth
$j = ReadJson "$tmp\course.json"
Add 'course page (mysql)' ($c -eq 200 -and $j.data.total -ge 1) ("total=" + $(if($j -and $j.data){$j.data.total}else{'n/a'}) + " http=$c")

# 7 exam ping
$c = Hit 'exam' "$gw/api/exam/ping" "$tmp\exam.json" $null $auth
$j = ReadJson "$tmp\exam.json"
Add 'exam ping' ($c -eq 200 -and $j.code -eq 200) ("status=" + $(if($j -and $j.data){$j.data.status}else{'n/a'}))

# 8 ai health
$c = Hit 'aih' "$gw/api/ai/health" "$tmp\aih.json"
$j = ReadJson "$tmp\aih.json"
Add 'ai health' ($c -eq 200 -and $j.status -eq 'UP') ($(if($j){$j.provider + '/' + $j.model}else{'n/a'}))

# 9 ai qa real model
$body2 = Join-Path $tmp 'qa.json'
[IO.File]::WriteAllText($body2, '{"question":"什么是数据库事务？一句话回答","course_id":1}', (New-Object Text.UTF8Encoding($false)))
$c = Hit 'qa' "$gw/api/ai/v1/qa" "$tmp\qa_res.json" 'POST' $auth $body2
$j = ReadJson "$tmp\qa_res.json"
$ans = if ($j -and $j.data) { $j.data.answer } else { '' }
Add 'ai qa (real llm)' ($c -eq 200 -and $ans.Length -gt 5) ("tokens=" + $(if($j -and $j.data){$j.data.usage.total_tokens}else{'n/a'}) + " len=" + $ans.Length)

# 10 ai embed local ollama
$body3 = Join-Path $tmp 'emb.json'
[IO.File]::WriteAllText($body3, '{"texts":["数据库事务的四大特性"]}', (New-Object Text.UTF8Encoding($false)))
$c = Hit 'emb' "$gw/api/ai/v1/embed" "$tmp\emb_res.json" 'POST' $auth $body3
$j = ReadJson "$tmp\emb_res.json"
Add 'ai embed (local ollama)' ($c -eq 200 -and $j.data.dim -gt 0) ("dim=" + $(if($j -and $j.data){$j.data.dim}else{'n/a'}))

# 11 forged header must be rejected
$c = Hit 'fake' "$gw/api/system/user/me" "$tmp\fake.json" $null @('-H','X-User-Id: 999')
Add 'forged header blocked' ($c -eq 401) ("http=$c")

# 12 frontend
$c = Hit 'web' 'http://127.0.0.1:5173/' "$tmp\web.html"
Add 'frontend 5173' ($c -eq 200) ("http=$c")

# 13 exam question bank stats
$c = Hit 'qs' "$gw/api/exam/subject/stats" "$tmp\qs.json" $null $auth
$j = ReadJson "$tmp\qs.json"
Add 'exam bank stats' ($c -eq 200 -and $j.data.single -ge 5) ("single=" + $(if($j -and $j.data){$j.data.single}else{'n/a'}))

# 14 exam paper detail
$c = Hit 'pap' "$gw/api/exam/paper/1" "$tmp\pap.json" $null $auth
$j = ReadJson "$tmp\pap.json"
Add 'exam paper detail' ($c -eq 200 -and $j.data.questionCount -ge 1) ("questions=" + $(if($j -and $j.data){$j.data.questionCount}else{'n/a'}))

# 15 my exam records
$c = Hit 'rec' "$gw/api/exam/answer/my-records" "$tmp\rec.json" $null $auth
$j = ReadJson "$tmp\rec.json"
$n = if ($j -and $j.data) { @($j.data).Count } else { 0 }
Add 'exam my records' ($c -eq 200 -and $n -ge 1) ("records=$n")
$results | Format-Table -AutoSize
$fail = @($results | Where-Object { -not $_.Pass }).Count
Write-Host ("RESULT: {0} passed, {1} failed, {2} total" -f ($results.Count - $fail), $fail, $results.Count)
$results | ConvertTo-Json -Depth 4 | Set-Content -Path (Join-Path $PSScriptRoot 'smoke-result.json') -Encoding UTF8