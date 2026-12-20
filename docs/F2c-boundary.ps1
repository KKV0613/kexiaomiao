# F2-c 边界验收：成绩服务拆分后的异常路径与判分规则边界
# 用法：powershell -ExecutionPolicy Bypass -File .\docs\F2c-boundary.ps1
# 主链路在 F2c-check.ps1；本脚本只测「不正常输入」「判分规则边角」「次数/时长限制」
$ErrorActionPreference = 'Continue'
$gw = 'http://127.0.0.1:8899'
$pass = 0; $fail = 0; $bugs = @()

function T($name, $cond, $detail) {
    if ($cond) { $script:pass++; Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green }
    else { $script:fail++; $script:bugs += $name; Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red }
}

# PS 5.1 收发中文都必须显式 UTF-8，否则会把客户端问题误判成服务问题
function PostJson($url, $token, $obj) {
    $f = Join-Path $env:TEMP ("b-" + [guid]::NewGuid().ToString('N') + ".json")
    $o = Join-Path $env:TEMP ("b-" + [guid]::NewGuid().ToString('N') + ".out")
    $json = $obj | ConvertTo-Json -Depth 8
    [IO.File]::WriteAllText($f, $json, (New-Object Text.UTF8Encoding $false))
    $cargs = @('-s', '-o', $o, '-X', 'POST', $url, '-H', 'Content-Type: application/json; charset=utf-8', '--data-binary', "@$f")
    if ($token) { $cargs += @('-H', "Authorization: Bearer $token") }
    & curl.exe @cargs | Out-Null
    $res = [IO.File]::ReadAllText($o, [Text.Encoding]::UTF8)
    Remove-Item -LiteralPath $f, $o -Force -ErrorAction SilentlyContinue
    if (-not $res) { return $null }
    return ($res | ConvertFrom-Json)
}
function GetJson($url, $token) {
    $o = Join-Path $env:TEMP ("b-" + [guid]::NewGuid().ToString('N') + ".out")
    $cargs = @('-s', '-o', $o, $url)
    if ($token) { $cargs += @('-H', "Authorization: Bearer $token") }
    & curl.exe @cargs | Out-Null
    $res = [IO.File]::ReadAllText($o, [Text.Encoding]::UTF8)
    Remove-Item -LiteralPath $o -Force -ErrorAction SilentlyContinue
    if (-not $res) { return $null }
    return ($res | ConvertFrom-Json)
}
function Login($u, $p) {
    $r = PostJson "$gw/api/auth/login" $null @{ username = $u; password = $p }
    return $r.data.token
}
function DeleteApi($url, $token) { Invoke-RestMethod $url -Method Delete -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 20 | Out-Null }

# 需要"让时间过去"的用例只能改库里的 start_time（等 60 分钟不现实）。
# 注意用 Start-Process 传 SQL：mysql.exe 会往 stderr 打密码警告，直接 & 调用在 Stop 模式下会被当终止错误。
function RunSql($sql) {
    $mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
    if (-not (Test-Path $mysql)) { return $false }
    $err = Join-Path $env:TEMP 'kxm-boundary-mysql.err'
    $p = Start-Process -FilePath $mysql -ArgumentList ('-uroot -p12345 -D kxm_exam -e "' + $sql + '"') -NoNewWindow -Wait -PassThru -RedirectStandardError $err
    return ($p.ExitCode -eq 0)
}

$admin = Login 'admin' 'admin123'
$teacher = Login 'teacher' 'teacher123'
$student = Login 'student' 'student123'
$preview = Login 'preview' 'admin123'
Write-Host ("登录：admin/teacher/student/preview = {0}/{1}/{2}/{3}" -f [bool]$admin,[bool]$teacher,[bool]$student,[bool]$preview) -ForegroundColor Cyan

# ---------------------------------------------------------------- 造数据
Write-Host "`n=== 0. 造一份混合题型卷 ===" -ForegroundColor Cyan
$qp = GetJson "$gw/api/exam/subject/page?type=0&pageNum=1&pageSize=5" $teacher
$singleId = $qp.data.list[0].id
$singleAns = (GetJson "http://127.0.0.1:9005/inner/question/0/$singleId" $null).data.answer
$singleScore = $qp.data.list[0].score
Write-Host ("单选基准题 id={0} 答案={1} 分值={2}" -f $singleId, $singleAns, $singleScore)

$qJudge = (PostJson "$gw/api/exam/subject" $teacher @{ type = 2; subjectName = "边界卷-判断题（正确=对）"; answer = "1"; score = 3; level = 1 }).data
$qMulti = (PostJson "$gw/api/exam/subject" $teacher @{
    type = 3; subjectName = "边界卷-多选题（答案 AC）"; answer = "AC"; score = 4; level = 1
    options = @(
        @{ optionName = "A"; optionContent = "甲" },
        @{ optionName = "B"; optionContent = "乙" },
        @{ optionName = "C"; optionContent = "丙" },
        @{ optionName = "D"; optionContent = "丁" })
}).data
$qFill = (PostJson "$gw/api/exam/subject" $teacher @{ type = 4; subjectName = "边界卷-填空题（两个空：北京|上海）"; answer = "北京|上海"; score = 4; level = 1 }).data
$qShort = (PostJson "$gw/api/exam/subject" $teacher @{ type = 1; subjectName = "边界卷-简答题（应进复核队列）"; answer = "要点一；要点二"; score = 10; level = 1 }).data
T "造 4 道题" ($qJudge -gt 0 -and $qMulti -gt 0 -and $qFill -gt 0 -and $qShort -gt 0) "judge=$qJudge multi=$qMulti fill=$qFill short=$qShort"

$subjects = @(
    @{ id = $singleId; type = 0 },
    @{ id = $qJudge; type = 2 },
    @{ id = $qMulti; type = 3 },
    @{ id = $qFill; type = 4 },
    @{ id = $qShort; type = 1 })
# 不限次（maxExamCnt=0）用来测重复开考 / 多条记录
$paper = PostJson "$gw/api/exam/paper" $teacher @{ examinationName = "F2C 边界校验卷"; status = 1; durationMinute = 60; maxExamCnt = 0; subjects = $subjects }
$paperId = $paper.data
T "建混合卷（不限次）" ($paper.code -eq 200 -and $paperId -gt 0) "paperId=$paperId"

# ---------------------------------------------------------------- A 开始作答边界
Write-Host "`n=== A. 开始作答的边界 ===" -ForegroundColor Cyan
$r = PostJson "$gw/api/exam/answer/start/999999" $student $null
T "A1 不存在的试卷被拒" ($r.code -ne 200) "code=$($r.code) msg=$($r.msg)"

$draft = PostJson "$gw/api/exam/paper" $teacher @{ examinationName = "F2C 草稿卷-不该能考"; status = 0; durationMinute = 30; subjects = $subjects }
$draftId = $draft.data
$r = PostJson "$gw/api/exam/answer/start/$draftId" $student $null
T "A2 草稿卷不能作答" ($r.code -ne 200) "code=$($r.code) msg=$($r.msg)"

$empty = PostJson "$gw/api/exam/paper" $teacher @{ examinationName = "F2C 空卷-不该能考"; status = 1; durationMinute = 30; subjects = @() }
if ($empty.code -eq 200 -and $empty.data -gt 0) {
    $r = PostJson "$gw/api/exam/answer/start/$($empty.data)" $student $null
    T "A3 空卷不能作答" ($r.code -ne 200) "code=$($r.code) msg=$($r.msg)"
    DeleteApi "$gw/api/exam/paper/$($empty.data)" $teacher
} else { T "A3 空卷不能作答" $true "skip：建空卷阶段就被拒（msg=$($empty.msg)）" }

$start = PostJson "$gw/api/exam/answer/start/$paperId" $student $null
$rid = $start.data.recordId
T "A4 正常开始（5 题）" ($start.code -eq 200 -and @($start.data.questions).Count -eq 5) "recordId=$rid questions=$(@($start.data.questions).Count) totalScore=$($start.data.totalScore)"
T "A5 返回截止时间" ($start.data.deadline -ne $null) "deadline=$($start.data.deadline)"
$again = PostJson "$gw/api/exam/answer/start/$paperId" $student $null
T "A6 未交卷时再点开始 = 续答同一条记录" ($again.data.recordId -eq $rid) "recordId=$($again.data.recordId)"

# A7/A8 超时用例放到 F 段单独做：不能在这里动 $rid 的 start_time，
# 否则后面的 C 段（判分）会因为"已超时/已交卷"全部连坐失败。

# ---------------------------------------------------------------- B 自动保存边界
Write-Host "`n=== B. 自动保存的边界 ===" -ForegroundColor Cyan
$r = PostJson "$gw/api/exam/answer/save" $admin @{ recordId = $rid; subjectId = $singleId; type = 0; answer = "A" }
T "B1 别人的答卷不能存（admin 存学生的）" ($r.code -eq 403) "code=$($r.code) msg=$($r.msg)"
$r = PostJson "$gw/api/exam/answer/save" $student @{ recordId = 99999999; subjectId = $singleId; type = 0; answer = "A" }
T "B2 不存在的答卷被拒" ($r.code -ne 200) "code=$($r.code) msg=$($r.msg)"
$r = PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid; subjectId = 999999; type = 0; answer = "A" }
T "B3 不属于本卷的题目被拒" ($r.code -ne 200) "code=$($r.code) msg=$($r.msg)"

# ---------------------------------------------------------------- C 判分规则边界
Write-Host "`n=== C. 判分规则边界（真实提交，不 mock） ===" -ForegroundColor Cyan
PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid; subjectId = $singleId; type = 0; answer = $singleAns.ToLower() } | Out-Null
PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid; subjectId = $qJudge; type = 2; answer = "对" } | Out-Null
PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid; subjectId = $qMulti; type = 3; answer = "C,A" } | Out-Null
PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid; subjectId = $qFill; type = 4; answer = " 北京 | 上海 " } | Out-Null
$r = PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid; subjectId = $qShort; type = 1; answer = "我的简答要点：先甲后乙" }
T "C0 简答能存" ($r.code -eq 200) "code=$($r.code)"

$sub = PostJson "$gw/api/exam/answer/submit/$rid" $student $null
$expect = $singleScore + 3 + 4 + 4
T "C1 交卷：客观题满分、简答待复核" ($sub.code -eq 200 -and $sub.data.score -eq $expect -and $sub.data.pendingManual -eq 1) "score=$($sub.data.score)/$expect pending=$($sub.data.pendingManual) correct=$($sub.data.correctNumber)"
$detail = @{}
foreach ($d in $sub.data.details) { $detail[[string]$d.subjectId] = $d }
T "C2 单选小写答案判对（大小写无关）" ($detail[[string]$singleId].correct -eq $true) "single.correct=$($detail[[string]$singleId].correct)"
T "C3 多选乱序+英文逗号判对" ($detail[[string]$qMulti].correct -eq $true) "multi.correct=$($detail[[string]$qMulti].correct)"
T "C4 判断「对」与答案「1」等价" ($detail[[string]$qJudge].correct -eq $true) "judge.correct=$($detail[[string]$qJudge].correct)"
T "C5 填空带空格判对（逐空比对）" ($detail[[string]$qFill].correct -eq $true) "fill.correct=$($detail[[string]$qFill].correct)"
T "C6 简答不进分、标记待判" ($detail[[string]$qShort].markStatus -eq 0 -and $detail[[string]$qShort].score -eq 0) "markStatus=$($detail[[string]$qShort].markStatus) score=$($detail[[string]$qShort].score)"

$r = PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid; subjectId = $singleId; type = 0; answer = "A" }
T "C7 已交卷的答卷不能再改答案" ($r.code -ne 200) "code=$($r.code) msg=$($r.msg)"

# 第二条记录：多选少选 + 全角竖线填空
$s2 = PostJson "$gw/api/exam/answer/start/$paperId" $student $null
$rid2 = $s2.data.recordId
T "C8 交卷后可再考（本卷不限次）→ 新记录" ($s2.code -eq 200 -and $rid2 -ne $rid) "rid1=$rid rid2=$rid2"
PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid2; subjectId = $qMulti; type = 3; answer = "A" } | Out-Null
PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid2; subjectId = $qFill; type = 4; answer = "北京｜上海" } | Out-Null
$sub2 = PostJson "$gw/api/exam/answer/submit/$rid2" $student $null
$d2 = @{}
foreach ($d in $sub2.data.details) { $d2[[string]$d.subjectId] = $d }
T "C9 多选少选不给分" ($d2[[string]$qMulti].correct -eq $false) "multi.correct=$($d2[[string]$qMulti].correct) score=$($d2[[string]$qMulti].score)"
T "C10 填空用全角竖线也能判对" ($d2[[string]$qFill].correct -eq $true) "fill.correct=$($d2[[string]$qFill].correct)"
T "C11 只答对填空题 = 4 分" ($sub2.data.score -eq 4) "score=$($sub2.data.score)"

# 第三条记录：填空只填一个空
$s3 = PostJson "$gw/api/exam/answer/start/$paperId" $student $null
$rid3 = $s3.data.recordId
PostJson "$gw/api/exam/answer/save" $student @{ recordId = $rid3; subjectId = $qFill; type = 4; answer = "北京" } | Out-Null
$sub3 = PostJson "$gw/api/exam/answer/submit/$rid3" $student $null
$d3 = @{}
foreach ($d in $sub3.data.details) { $d3[[string]$d.subjectId] = $d }
T "C12 填空少填一个空判错（空数不一致）" ($d3[[string]$qFill].correct -eq $false) "fill.correct=$($d3[[string]$qFill].correct)"
T "C13 只答错一题也能正常交卷（0 分不报错）" ($sub3.code -eq 200 -and $sub3.data.score -eq 0) "score=$($sub3.data.score) pending=$($sub3.data.pendingManual)"

# 限次卷：maxExamCnt=1
$limit = PostJson "$gw/api/exam/paper" $teacher @{ examinationName = "F2C 限次卷-只能考一次"; status = 1; durationMinute = 30; maxExamCnt = 1; subjects = @(@{ id = $singleId; type = 0 }) }
$limitId = $limit.data
$ls = PostJson "$gw/api/exam/answer/start/$limitId" $student $null
$lrid = $ls.data.recordId
PostJson "$gw/api/exam/answer/save" $student @{ recordId = $lrid; subjectId = $singleId; type = 0; answer = $singleAns } | Out-Null
PostJson "$gw/api/exam/answer/submit/$lrid" $student $null | Out-Null
$r = PostJson "$gw/api/exam/answer/start/$limitId" $student $null
T "C14 限次卷（maxExamCnt=1）交卷后再开被拒" ($r.code -ne 200) "code=$($r.code) msg=$($r.msg)"

# ---------------------------------------------------------------- D 查询边界
Write-Host "`n=== D. 查询与分页边界 ===" -ForegroundColor Cyan
$r = GetJson "$gw/api/exam/answer/record/99999999" $teacher
T "D1 不存在的答卷详情被拒" ($r.code -ne 200) "code=$($r.code) msg=$($r.msg)"
$r = GetJson "$gw/api/exam/answer/records?pageNum=1&pageSize=1000" $teacher
T "D2 pageSize=1000 不报错（服务端夹到 500）" ($r.code -eq 200) "size=$($r.data.pageSize)"
$r = GetJson "$gw/api/exam/answer/records?pageNum=9999&pageSize=10" $teacher
T "D3 页码越界返回空列表" ($r.code -eq 200 -and @($r.data.list).Count -eq 0) "total=$($r.data.total) list=$(@($r.data.list).Count)"
$r = GetJson "$gw/api/exam/answer/records?examId=999999" $teacher
T "D4 按不存在试卷过滤 → 0 条" ($r.code -eq 200 -and $r.data.total -eq 0) "total=$($r.data.total)"
$r = GetJson "$gw/api/exam/answer/stats" $student
T "D5 学情统计只算本人已交卷" ($r.code -eq 200 -and $r.data.submitted -ge 3) "submitted=$($r.data.submitted) best=$($r.data.bestScore)"

# ---------------------------------------------------------------- E 角色边界
Write-Host "`n=== E. 角色边界 ===" -ForegroundColor Cyan
$r = GetJson "$gw/api/exam/answer/records" $preview
T "E1 preview 不能看全班成绩" ($r.code -eq 403) "code=$($r.code)"
$r = GetJson "$gw/api/exam/answer/my-records" $preview
T "E2 preview 可以看自己的成绩（空）" ($r.code -eq 200) "records=$(@($r.data).Count)"
$r = PostJson "$gw/api/exam/answer/start/$paperId" $preview $null
T "E3 preview 不能参加考试" ($r.code -eq 403) "code=$($r.code)"

# ---------------------------------------------------------------- F 时长边界
Write-Host "`n=== F. 考试时长边界（用 SQL 把 start_time 前移，模拟时间用完） ===" -ForegroundColor Cyan
$tp = PostJson "$gw/api/exam/paper" $teacher @{ examinationName = "F2C 时长边界卷"; status = 1; durationMinute = 60; maxExamCnt = 0; subjects = @(@{ id = $singleId; type = 0 }) }
$tpId = $tp.data
$ts = PostJson "$gw/api/exam/answer/start/$tpId" $student $null
$trid = $ts.data.recordId
$ok = RunSql "UPDATE exam_examination_record SET start_time = DATE_SUB(NOW(), INTERVAL 2 HOUR) WHERE id=$trid;"
T "F1 造超时场景（start_time 前移 2 小时）" ($ok -and $trid -gt 0) "paperId=$tpId recordId=$trid sqlOk=$ok"
$r = PostJson "$gw/api/exam/answer/save" $student @{ recordId = $trid; subjectId = $singleId; type = 0; answer = "A" }
T "F2 超时后不能再改答案" ($r.code -ne 200) "code=$($r.code) msg=$($r.msg)"
$r = PostJson "$gw/api/exam/answer/submit/$trid" $student $null
T "F3 超时仍允许交卷（按已答计分）" ($r.code -eq 200) "code=$($r.code) score=$($r.data.score)"

# ---------------------------------------------------------------- 清理
Write-Host "`n=== 9. 清理 ===" -ForegroundColor Cyan
$my = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$ids = @($rid, $rid2, $rid3, $trid, $lrid) -join ','
& $my -uroot -p12345 -D kxm_exam -e "DELETE FROM exam_answer WHERE exam_record_id IN ($ids); DELETE FROM exam_examination_record WHERE id IN ($ids);" 2>$null | Out-Null
foreach ($id in @($paperId, $draftId, $limitId, $tpId)) { DeleteApi "$gw/api/exam/paper/$id" $teacher }
foreach ($pair in @(@(2, $qJudge), @(3, $qMulti), @(4, $qFill), @(1, $qShort))) {
    DeleteApi "$gw/api/exam/subject/$($pair[0])/$($pair[1])" $teacher
}
$left = & $my -uroot -p12345 -D kxm_exam -N -e "SELECT COUNT(*) FROM exam_examination_record WHERE id IN ($ids);" 2>$null
T "测试答卷与题目已清理" ("$left".Trim() -eq '0') "records=$left"

Write-Host ""
Write-Host ("RESULT: {0} passed, {1} failed" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { Write-Host ("FAILED: " + ($bugs -join ' | ')) -ForegroundColor Red; exit 1 }