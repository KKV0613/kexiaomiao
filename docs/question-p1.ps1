# P1-4 题库五题型 CRUD / 编辑 / 越权 / 引用保护 边界验收（测试先行：先红灯→修→绿）
# 覆盖：
#   A 五题型新增与读取（GET 单题、列表关键词、统计、参数校验异常）
#   B 五题型编辑 PUT（字段/选项替换/索引/异常：题型不可改、不存在、参数非法）
#   C 删除与引用保护（草稿卷/已发布卷引用时编辑与删除均拒绝；删卷后恢复；重复删/错题型/不存在）
#   D 权限越权（student/preview 403、无 token 401、admin 允许）
#   E 与后续功能衔接（编辑后 inner 取题、组卷卷面/判分参考答案使用新内容）
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File .\docs\question-p1.ps1
$ErrorActionPreference = 'Continue'
$gw = 'http://127.0.0.1:8899/api'
$qs = 'http://127.0.0.1:9005'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$pass = 0; $fail = 0; $bugs = @()

function T($name, $cond, $detail = '') {
    if ($cond) { $script:pass++; Write-Host ("[PASS] {0}  {1}" -f $name, $detail) -ForegroundColor Green }
    else { $script:fail++; $script:bugs += $name; Write-Host ("[FAIL] {0}  {1}" -f $name, $detail) -ForegroundColor Red }
}

function Sql($q) {
    return (& $mysql -uroot -p12345 --default-character-set=utf8mb4 -D kxm_exam -N -B -e $q 2>$null | Out-String).Trim()
}

function Login($u, $p) {
    $body = @{ username = $u; password = $p } | ConvertTo-Json
    $r = Invoke-RestMethod -Uri "$gw/auth/login" -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 20
    return $r.data.token
}

function Req($method, $url, $obj, $token, [int]$timeout = 30) {
    $f = Join-Path $env:TEMP ("p14-" + [guid]::NewGuid().ToString('N') + ".req")
    $o = Join-Path $env:TEMP ("p14-" + [guid]::NewGuid().ToString('N') + ".out")
    $cargs = @('-s', '-o', $o, '-w', '%{http_code}', '-X', $method, $url, '--max-time', "$timeout")
    if ($null -ne $obj) {
        [IO.File]::WriteAllText($f, ($obj | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding $false))
        $cargs += @('-H', 'Content-Type: application/json; charset=utf-8', '--data-binary', "@$f")
    }
    if ($token) { $cargs += @('-H', "Authorization: Bearer $token") }
    $st = (& curl.exe @cargs) -join ''
    if (-not (Test-Path $o)) { $st = (& curl.exe @cargs) -join '' }
    $code = 0; [void][int]::TryParse("$st".Trim(), [ref]$code)
    $txt = ''
    if (Test-Path $o) { $txt = [IO.File]::ReadAllText($o, [Text.Encoding]::UTF8) }
    Remove-Item -LiteralPath $f, $o -Force -ErrorAction SilentlyContinue
    $json = $null; if ($txt) { try { $json = $txt | ConvertFrom-Json } catch { } }
    return [pscustomobject]@{ Status = $code; Text = $txt; Json = $json; Code = $(if ($json) { $json.code } else { $null }); Msg = $(if ($json) { $json.msg } else { $null }); Data = $(if ($json) { $json.data } else { $null }) }
}

function OkBiz($r) { return ($r.Status -eq 200 -and $r.Code -eq 200) }
function BizErr($r, $pat = '') {
    $not5xx = ($r.Status -lt 500 -and $r.Code -ne 500 -and $r.Code -ne 503)
    $isErr = (-not (OkBiz $r)) -and $not5xx
    if ($pat) { return ($isErr -and ("$($r.Msg)" -match $pat)) }
    return $isErr
}

# 清理前缀 P1Q- 的全部测试数据（物理清理，幂等）
function Clean-Test {
    Sql "DELETE a FROM exam_answer a JOIN exam_examination_record r ON a.exam_record_id=r.id JOIN exam_examination e ON r.examination_id=e.id WHERE e.examination_name LIKE 'P1Q-%'" | Out-Null
    Sql "DELETE r FROM exam_examination_record r JOIN exam_examination e ON r.examination_id=e.id WHERE e.examination_name LIKE 'P1Q-%'" | Out-Null
    Sql "DELETE s FROM exam_examination_subject s JOIN exam_examination e ON s.examination_id=e.id WHERE e.examination_name LIKE 'P1Q-%'" | Out-Null
    Sql "DELETE FROM exam_examination WHERE examination_name LIKE 'P1Q-%'" | Out-Null
    # 删题目索引（按题型表分别收 id，避免只按 subject_id 误删其它题型索引）
    $chIds = @(((Sql "SELECT id FROM exam_subject_choices WHERE subject_name LIKE 'P1Q-%'") -split "`r?`n") | Where-Object { $_ -match '^\d+$' })
    $juIds = @(((Sql "SELECT id FROM exam_subject_judgement WHERE subject_name LIKE 'P1Q-%'") -split "`r?`n") | Where-Object { $_ -match '^\d+$' })
    $fiIds = @(((Sql "SELECT id FROM exam_subject_fill_blank WHERE subject_name LIKE 'P1Q-%'") -split "`r?`n") | Where-Object { $_ -match '^\d+$' })
    $shIds = @(((Sql "SELECT id FROM exam_subject_short_answer WHERE subject_name LIKE 'P1Q-%'") -split "`r?`n") | Where-Object { $_ -match '^\d+$' })
    if ($chIds.Count -gt 0) {
        $in = $chIds -join ','
        Sql "DELETE FROM exam_subject_option WHERE subject_choices_id IN ($in)" | Out-Null
        Sql "DELETE FROM exam_subjects WHERE type IN (0,3) AND subject_id IN ($in)" | Out-Null
        Sql "DELETE FROM exam_subject_choices WHERE id IN ($in)" | Out-Null
    }
    if ($juIds.Count -gt 0) { $in = $juIds -join ','; Sql "DELETE FROM exam_subjects WHERE type=2 AND subject_id IN ($in)" | Out-Null; Sql "DELETE FROM exam_subject_judgement WHERE id IN ($in)" | Out-Null }
    if ($fiIds.Count -gt 0) { $in = $fiIds -join ','; Sql "DELETE FROM exam_subjects WHERE type=4 AND subject_id IN ($in)" | Out-Null; Sql "DELETE FROM exam_subject_fill_blank WHERE id IN ($in)" | Out-Null }
    if ($shIds.Count -gt 0) { $in = $shIds -join ','; Sql "DELETE FROM exam_subjects WHERE type=1 AND subject_id IN ($in)" | Out-Null; Sql "DELETE FROM exam_subject_short_answer WHERE id IN ($in)" | Out-Null }
}

Clean-Test
$teacher = Login 'teacher' 'teacher123'
$admin   = Login 'admin' 'admin123'
$student = Login 'student' 'student123'
$preview = Login 'preview' 'admin123'

$created = @()   # 记录创建的 (type,id) 以便清理/删除
function New-Q($body) {
    $r = Req 'POST' "$gw/exam/subject" $body $teacher
    if (OkBiz $r) {
        $id = [long]$r.Data
        $script:created += [pscustomobject]@{ type = [int]$body.type; id = $id }
        return $id
    }
    return 0
}
function Get-Q($type, $id, $tok = $teacher) { return Req 'GET' "$gw/exam/subject/$type/$id" $null $tok }
function Put-Q($type, $id, $body, $tok = $teacher) { return Req 'PUT' "$gw/exam/subject/$type/$id" $body $tok }
function Del-Q($type, $id, $tok = $teacher) { return Req 'DELETE' "$gw/exam/subject/$type/$id" $null $tok }

try {
    # ================================================================ A 创建与读取
    Write-Host "`n=== A. 五题型新增与读取 ===" -ForegroundColor Cyan
    $sBefore = (Req 'GET' "$gw/exam/subject/stats" $null $teacher).Data

    $rBadType = Req 'POST' "$gw/exam/subject" @{ type = 5; subjectName = 'P1Q-非法题型'; answer = 'A' } $teacher
    T 'A0 新增：不支持题型 type=5 被拒（无 5xx）' (BizErr $rBadType '题型') "code=$($rBadType.Code) msg=$($rBadType.Msg)"

    $idSingle = New-Q @{
        type = 0; subjectName = 'P1Q-单选-创建'; answer = 'B'; score = 5; level = 2; analysis = '单选解析'; categoryId = 1
        options = @(
            @{ optionName = 'A'; optionContent = '选项甲' }, @{ optionName = 'B'; optionContent = '选项乙' },
            @{ optionName = 'C'; optionContent = '选项丙' }, @{ optionName = 'D'; optionContent = '选项丁' })
    }
    $g = Get-Q 0 $idSingle
    $opts = @($g.Data.options)
    T 'A1 新增单选 + GET 单题：字段与 4 个选项正确' ($idSingle -gt 0 -and (OkBiz $g) -and $g.Data.subjectName -eq 'P1Q-单选-创建' -and $g.Data.answer -eq 'B' -and $g.Data.level -eq 2 -and $opts.Count -eq 4 -and $opts[1].optionContent -eq '选项乙') "id=$idSingle opts=$($opts.Count) code=$($g.Code)"

    $idMulti = New-Q @{
        type = 3; subjectName = 'P1Q-多选-创建'; answer = 'AC'; score = 6; level = 3; analysis = '多选解析'
        options = @(
            @{ optionName = 'A'; optionContent = '甲' }, @{ optionName = 'B'; optionContent = '乙' },
            @{ optionName = 'C'; optionContent = '丙' }, @{ optionName = 'D'; optionContent = '丁' })
    }
    $g = Get-Q 3 $idMulti
    T 'A2 新增多选 + GET：答案 AC、4 个选项' ($idMulti -gt 0 -and (OkBiz $g) -and $g.Data.type -eq 3 -and $g.Data.answer -eq 'AC' -and @($g.Data.options).Count -eq 4) "id=$idMulti code=$($g.Code)"

    $idJudge = New-Q @{ type = 2; subjectName = 'P1Q-判断-创建'; answer = '0'; score = 3; level = 1; analysis = '判断解析' }
    $g = Get-Q 2 $idJudge
    T 'A3 新增判断 + GET：答案 0、分值 3' ($idJudge -gt 0 -and (OkBiz $g) -and $g.Data.answer -eq '0' -and $g.Data.score -eq 3) "id=$idJudge code=$($g.Code)"

    $idFill = New-Q @{ type = 4; subjectName = 'P1Q-填空-创建'; answer = '北京|上海'; score = 4; level = 1 }
    $g = Get-Q 4 $idFill
    T 'A4 新增填空 + GET：多空答案 北京|上海' ($idFill -gt 0 -and (OkBiz $g) -and $g.Data.answer -eq '北京|上海' -and $g.Data.type -eq 4) "id=$idFill code=$($g.Code)"

    $idShort = New-Q @{ type = 1; subjectName = 'P1Q-简答-创建'; answer = '要点一；要点二'; score = 10; level = 1 }
    $g = Get-Q 1 $idShort
    T 'A5 新增简答 + GET：答案/分值正确' ($idShort -gt 0 -and (OkBiz $g) -and $g.Data.answer -eq '要点一；要点二' -and $g.Data.score -eq 10) "id=$idShort code=$($g.Code)"

    # 列表关键词：五题型都应支持（填空/简答当前实现忽略 keyword，预期红）
    $ps = Req 'GET' "$gw/exam/subject/page?type=0&pageNum=1&pageSize=20&keyword=P1Q-%E5%8D%95%E9%80%89" $null $teacher
    $pm = Req 'GET' "$gw/exam/subject/page?type=3&pageNum=1&pageSize=20&keyword=P1Q" $null $teacher
    $pj = Req 'GET' "$gw/exam/subject/page?type=2&pageNum=1&pageSize=20&keyword=P1Q" $null $teacher
    $pf = Req 'GET' "$gw/exam/subject/page?type=4&pageNum=1&pageSize=20&keyword=P1Q" $null $teacher
    $ph = Req 'GET' "$gw/exam/subject/page?type=1&pageNum=1&pageSize=20&keyword=P1Q" $null $teacher
    T 'A6 题库分页关键词：单选/多选/判断按关键词命中（且只返回本前缀）' ((@($ps.Data.list).Count -ge 1) -and (@($pm.Data.list).Count -ge 1) -and (@($pj.Data.list).Count -ge 1) -and (@($ps.Data.list | Where-Object { $_.subjectName -notmatch 'P1Q' }).Count -eq 0)) "single=$(@($ps.Data.list).Count) multi=$(@($pm.Data.list).Count) judge=$(@($pj.Data.list).Count)"
    T 'A7 题库分页关键词：填空题按关键词过滤（当前实现忽略 keyword → 预期红）' ((OkBiz $pf) -and (@($pf.Data.list).Count -eq 1) -and (@($pf.Data.list)[0].subjectName -match 'P1Q-填空-创建')) "rows=$(@($pf.Data.list).Count) total=$($pf.Data.total)"
    T 'A8 题库分页关键词：简答题按关键词过滤（当前实现忽略 keyword → 预期红）' ((OkBiz $ph) -and (@($ph.Data.list).Count -eq 1) -and (@($ph.Data.list)[0].subjectName -match 'P1Q-简答-创建')) "rows=$(@($ph.Data.list).Count) total=$($ph.Data.total)"

    $sAfter = (Req 'GET' "$gw/exam/subject/stats" $null $teacher).Data
    T 'A9 统计：五题型各 +1、总数 +5' (($sAfter.single - $sBefore.single) -eq 1 -and ($sAfter.multiple - $sBefore.multiple) -eq 1 -and ($sAfter.judgement - $sBefore.judgement) -eq 1 -and ($sAfter.fillBlank - $sBefore.fillBlank) -eq 1 -and ($sAfter.shortAnswer - $sBefore.shortAnswer) -eq 1 -and ($sAfter.total - $sBefore.total) -eq 5) "before=$($sBefore.total) after=$($sAfter.total) diff=$(($sAfter.single-$sBefore.single)),$(($sAfter.multiple-$sBefore.multiple)),$(($sAfter.judgement-$sBefore.judgement)),$(($sAfter.fillBlank-$sBefore.fillBlank)),$(($sAfter.shortAnswer-$sBefore.shortAnswer))"

    $e1 = Req 'POST' "$gw/exam/subject" @{ type = 0; subjectName = '   '; answer = 'A' } $teacher
    $e2 = Req 'POST' "$gw/exam/subject" @{ type = 0; subjectName = 'P1Q-空答案'; answer = '' } $teacher
    $e3 = Req 'POST' "$gw/exam/subject" @{ type = 2; subjectName = 'P1Q-零分'; answer = '1'; score = 0 } $teacher
    $e4 = Req 'POST' "$gw/exam/subject" @{ type = 2; subjectName = 'P1Q-超分'; answer = '1'; score = 101 } $teacher
    $e5 = Req 'POST' "$gw/exam/subject" @{ subjectName = 'P1Q-缺题型'; answer = 'A' } $teacher
    $e6 = Req 'POST' "$gw/exam/subject" @{ type = 0; subjectName = 'P1Q-空选项'; answer = 'A'; options = @() } $teacher
    $e7 = Req 'POST' "$gw/exam/subject" @{ type = 0; subjectName = 'P1Q-空选项内容'; answer = 'A'; options = @(@{ optionName = 'A'; optionContent = '' }, @{ optionName = 'B'; optionContent = '乙' }) } $teacher
    T 'A10 新增异常：空/空白题干、空答案、分值越界(0/101)、缺题型 均被拒且非 5xx' ((BizErr $e1) -and (BizErr $e2) -and (BizErr $e3) -and (BizErr $e4) -and (BizErr $e5)) "e1=$($e1.Code)/$($e1.Msg) e2=$($e2.Code) e3=$($e3.Code) e4=$($e4.Code) e5=$($e5.Code)"
    T 'A11 新增异常：选择题显式空选项/选项内容为空 被拒' ((BizErr $e6 '选项') -and (BizErr $e7 '选项')) "e6=$($e6.Code)/$($e6.Msg) e7=$($e7.Code)/$($e7.Msg)"

    $gMissing = Get-Q 0 99999999
    $gBadGet = Get-Q 9 1
    $gCrossType = Get-Q 3 $idSingle
    T 'A12 GET 不存在题目：报「题目不存在」且非 500' (BizErr $gMissing '题目不存在') "status=$($gMissing.Status) code=$($gMissing.Code) msg=$($gMissing.Msg)"
    T 'A13 GET 非法题型 type=9：报「不支持的题型」' (BizErr $gBadGet '不支持') "code=$($gBadGet.Code) msg=$($gBadGet.Msg)"
    T 'A14 GET 用错题型（单选 id 走多选接口）：报「题目不存在」，不得串题' (BizErr $gCrossType '题目不存在') "code=$($gCrossType.Code) msg=$($gCrossType.Msg)"

    # ================================================================ B 五题型编辑
    Write-Host "`n=== B. 五题型编辑 PUT ===" -ForegroundColor Cyan
    $putSingle = Put-Q 0 $idSingle @{
        type = 0; subjectName = 'P1Q-单选-已改'; answer = 'E'; score = 7; level = 4; analysis = '单选新解析'; categoryId = 1
        options = @(
            @{ optionName = 'A'; optionContent = '新A' }, @{ optionName = 'B'; optionContent = '新B' },
            @{ optionName = 'C'; optionContent = '新C' }, @{ optionName = 'D'; optionContent = '新D' },
            @{ optionName = 'E'; optionContent = '新E' })
    }
    $g = Get-Q 0 $idSingle
    $opts = @($g.Data.options)
    $oldOpts = Sql "SELECT COUNT(*) FROM exam_subject_option WHERE subject_choices_id=$idSingle AND is_deleted=1"
    $visOpts = Sql "SELECT COUNT(*) FROM exam_subject_option WHERE subject_choices_id=$idSingle AND is_deleted=0"
    $idxCat = Sql "SELECT category_id FROM exam_subjects WHERE type=0 AND subject_id=$idSingle AND is_deleted=0"
    T 'B1 编辑单选：题干/答案 E/分值/难度/解析/分类 全部生效' ((OkBiz $putSingle) -and (OkBiz $g) -and $g.Data.subjectName -eq 'P1Q-单选-已改' -and $g.Data.answer -eq 'E' -and $g.Data.score -eq 7 -and $g.Data.level -eq 4 -and $g.Data.analysis -eq '单选新解析' -and "$($g.Data.categoryId)" -eq '1') "put=$($putSingle.Code)/$($putSingle.Msg) name=$($g.Data.subjectName) ans=$($g.Data.answer)"
    T 'B2 编辑单选：选项整体替换为 5 个（旧 4 行逻辑删除、可见 5 行）' ($opts.Count -eq 5 -and $opts[4].optionName -eq 'E' -and $opts[4].optionContent -eq '新E' -and $oldOpts -eq '4' -and $visOpts -eq '5') "opts=$($opts.Count) oldDeleted=$oldOpts visible=$visOpts"
    T 'B3 编辑单选：exam_subjects 索引分类同步更新' ($idxCat -eq '1') "category_id=$idxCat"

    $putMulti = Put-Q 3 $idMulti @{
        type = 3; subjectName = 'P1Q-多选-已改'; answer = 'BD'; score = 8; level = 5; analysis = '多选新解析'; categoryId = 1
        options = @(
            @{ optionName = 'A'; optionContent = '改A' }, @{ optionName = 'B'; optionContent = '改B' },
            @{ optionName = 'C'; optionContent = '改C' }, @{ optionName = 'D'; optionContent = '改D' })
    }
    $g = Get-Q 3 $idMulti
    T 'B4 编辑多选：答案 BD、选项内容全部更新' ((OkBiz $putMulti) -and (OkBiz $g) -and $g.Data.subjectName -eq 'P1Q-多选-已改' -and $g.Data.answer -eq 'BD' -and @($g.Data.options).Count -eq 4 -and @($g.Data.options)[3].optionContent -eq '改D') "put=$($putMulti.Code)/$($putMulti.Msg) opts=$(@($g.Data.options).Count)"

    $putJudge = Put-Q 2 $idJudge @{ type = 2; subjectName = 'P1Q-判断-已改'; answer = '1'; score = 4; level = 2; analysis = '判断新解析' }
    $g = Get-Q 2 $idJudge
    T 'B5 编辑判断：题干/答案 1/分值/难度/解析生效' ((OkBiz $putJudge) -and (OkBiz $g) -and $g.Data.subjectName -eq 'P1Q-判断-已改' -and $g.Data.answer -eq '1' -and $g.Data.score -eq 4 -and $g.Data.level -eq 2) "put=$($putJudge.Code)/$($putJudge.Msg)"

    $putFill = Put-Q 4 $idFill @{ type = 4; subjectName = 'P1Q-填空-已改'; answer = '杭州|苏州'; score = 6; level = 2 }
    $g = Get-Q 4 $idFill
    T 'B6 编辑填空：多空答案改为 杭州|苏州' ((OkBiz $putFill) -and (OkBiz $g) -and $g.Data.subjectName -eq 'P1Q-填空-已改' -and $g.Data.answer -eq '杭州|苏州' -and $g.Data.score -eq 6) "put=$($putFill.Code)/$($putFill.Msg)"

    $putShort = Put-Q 1 $idShort @{ type = 1; subjectName = 'P1Q-简答-已改'; answer = '新要点A；新要点B'; score = 12; level = 3 }
    $g = Get-Q 1 $idShort
    T 'B7 编辑简答：参考答案与分值更新' ((OkBiz $putShort) -and (OkBiz $g) -and $g.Data.subjectName -eq 'P1Q-简答-已改' -and $g.Data.answer -eq '新要点A；新要点B' -and $g.Data.score -eq 12) "put=$($putShort.Code)/$($putShort.Msg)"

    # 选择题 PUT 未传 options（null）：保留原选项，只改题干
    $putKeep = Put-Q 0 $idSingle @{ type = 0; subjectName = 'P1Q-单选-只改题干'; answer = 'C'; score = 7; level = 4; analysis = '单选新解析'; categoryId = 1 }
    $g = Get-Q 0 $idSingle
    T 'B8 编辑单选不传 options：仅改字段，原 5 个选项保留' ((OkBiz $putKeep) -and (OkBiz $g) -and $g.Data.subjectName -eq 'P1Q-单选-只改题干' -and $g.Data.answer -eq 'C' -and @($g.Data.options).Count -eq 5 -and @($g.Data.options)[0].optionContent -eq '新A') "put=$($putKeep.Code) opts=$(@($g.Data.options).Count)"

    $badType = Put-Q 0 $idSingle @{ type = 2; subjectName = 'P1Q-改题型'; answer = '1' }
    $g = Get-Q 0 $idSingle
    T 'B9 编辑异常：请求体 type 与路径不一致（改题型）被拒，原题不变' ((BizErr $badType '题型') -and $g.Data.subjectName -eq 'P1Q-单选-只改题干') "code=$($badType.Code) msg=$($badType.Msg)"
    $badMiss = Put-Q 0 99999999 @{ type = 0; subjectName = 'P1Q-不存在'; answer = 'A' }
    T 'B10 编辑异常：不存在的题目报「题目不存在」' (BizErr $badMiss '题目不存在') "code=$($badMiss.Code) msg=$($badMiss.Msg)"
    $badTypePath = Put-Q 9 1 @{ type = 9; subjectName = 'P1Q-非法'; answer = 'A' }
    T 'B11 编辑异常：非法路径题型 type=9 被拒' (BizErr $badTypePath '题型') "code=$($badTypePath.Code) msg=$($badTypePath.Msg)"
    $badBlank = Put-Q 0 $idSingle @{ type = 0; subjectName = '   '; answer = 'C' }
    $badBlankAns = Put-Q 0 $idSingle @{ type = 0; subjectName = 'P1Q-空白答案'; answer = '   ' }
    $badScore = Put-Q 0 $idSingle @{ type = 0; subjectName = 'P1Q-零分'; answer = 'C'; score = 0 }
    $badOpts = Put-Q 0 $idSingle @{ type = 0; subjectName = 'P1Q-空选项'; answer = 'C'; options = @() }
    $g = Get-Q 0 $idSingle
    T 'B12 编辑异常：空白题干/空白答案/分值 0/显式空选项 均被拒且原题不变' ((BizErr $badBlank) -and (BizErr $badBlankAns) -and (BizErr $badScore) -and (BizErr $badOpts '选项') -and $g.Data.subjectName -eq 'P1Q-单选-只改题干' -and @($g.Data.options).Count -eq 5) "blank=$($badBlank.Code) ans=$($badBlankAns.Code) score=$($badScore.Code) opts=$($badOpts.Code)"

    # ================================================================ C 删除 与 被试卷引用保护
    Write-Host "`n=== C. 删除与试卷引用保护 ===" -ForegroundColor Cyan
    $idDraftRef = New-Q @{ type = 0; subjectName = 'P1Q-引用-草稿卷'; answer = 'A'; score = 5; level = 1; options = @(@{ optionName = 'A'; optionContent = '甲' }, @{ optionName = 'B'; optionContent = '乙' }) }
    $idPubRef = New-Q @{ type = 0; subjectName = 'P1Q-引用-已发布卷'; answer = 'B'; score = 5; level = 1; options = @(@{ optionName = 'A'; optionContent = '甲' }, @{ optionName = 'B'; optionContent = '乙' }) }
    $pDraft = Req 'POST' "$gw/exam/paper" @{ examinationName = 'P1Q-草稿引用卷'; status = 0; durationMinute = 30; maxExamCnt = 0; subjects = @(@{ type = 0; id = $idDraftRef }) } $teacher
    $pPub = Req 'POST' "$gw/exam/paper" @{ examinationName = 'P1Q-已发布引用卷'; status = 1; durationMinute = 30; maxExamCnt = 0; subjects = @(@{ type = 0; id = $idPubRef }) } $teacher
    $pDraftId = if (OkBiz $pDraft) { [long]$pDraft.Data } else { 0 }
    $pPubId = if (OkBiz $pPub) { [long]$pPub.Data } else { 0 }
    T 'C0 造引用数据：草稿卷/已发布卷各引用 1 道新题' ($pDraftId -gt 0 -and $pPubId -gt 0 -and $idDraftRef -gt 0 -and $idPubRef -gt 0) "draftPaper=$pDraftId pubPaper=$pPubId q1=$idDraftRef q2=$idPubRef"

    $putRefDraft = Put-Q 0 $idDraftRef @{ type = 0; subjectName = 'P1Q-草稿引用-想改'; answer = 'A'; score = 5; level = 1; options = @(@{ optionName = 'A'; optionContent = '甲' }, @{ optionName = 'B'; optionContent = '乙' }) }
    $g = Get-Q 0 $idDraftRef
    T 'C1 被草稿卷引用的题目：PUT 编辑被拒（提示已被试卷引用），原题不变' ((BizErr $putRefDraft '已被试卷引用') -and $g.Data.subjectName -eq 'P1Q-引用-草稿卷') "code=$($putRefDraft.Code) msg=$($putRefDraft.Msg)"
    $delRefDraft = Del-Q 0 $idDraftRef
    $g = Get-Q 0 $idDraftRef
    T 'C2 被草稿卷引用的题目：DELETE 被拒，题目仍存在' ((BizErr $delRefDraft '已被试卷引用') -and (OkBiz $g)) "code=$($delRefDraft.Code) msg=$($delRefDraft.Msg)"

    $putRefPub = Put-Q 0 $idPubRef @{ type = 0; subjectName = 'P1Q-发布引用-想改'; answer = 'B'; score = 5; level = 1; options = @(@{ optionName = 'A'; optionContent = '甲' }, @{ optionName = 'B'; optionContent = '乙' }) }
    $delRefPub = Del-Q 0 $idPubRef
    $g = Get-Q 0 $idPubRef
    T 'C3 被已发布卷引用的题目：PUT 与 DELETE 均被拒，题目不变' ((BizErr $putRefPub '已被试卷引用') -and (BizErr $delRefPub '已被试卷引用') -and (OkBiz $g) -and $g.Data.subjectName -eq 'P1Q-引用-已发布卷') "put=$($putRefPub.Code)/$($putRefPub.Msg) del=$($delRefPub.Code)/$($delRefPub.Msg)"
    $pd = Req 'GET' "$gw/exam/paper/$pPubId" $null $teacher
    T 'C4 引用保护期间试卷卷面仍正常（1 题、题干未变）' ((OkBiz $pd) -and @($pd.Data.questions).Count -eq 1 -and @($pd.Data.questions)[0].subjectName -eq 'P1Q-引用-已发布卷') "questions=$(@($pd.Data.questions).Count)"

    # 删卷后解除引用
    $delPaper1 = Req 'DELETE' "$gw/exam/paper/$pDraftId" $null $teacher
    $putAfter = Put-Q 0 $idDraftRef @{ type = 0; subjectName = 'P1Q-草稿引用-删卷后可改'; answer = 'A'; score = 5; level = 1; options = @(@{ optionName = 'A'; optionContent = '甲' }, @{ optionName = 'B'; optionContent = '乙' }) }
    $delAfter = Del-Q 0 $idDraftRef
    T 'C5 删除草稿卷后：原引用解除，题目可编辑再删除' ((OkBiz $delPaper1) -and (OkBiz $putAfter) -and (OkBiz $delAfter)) "paper=$($delPaper1.Code) put=$($putAfter.Code) del=$($delAfter.Code)"

    $delPaper2 = Req 'DELETE' "$gw/exam/paper/$pPubId" $null $teacher
    $delPubAfter = Del-Q 0 $idPubRef
    T 'C6 删除已发布卷（无作答）后：原引用解除，题目可删除' ((OkBiz $delPaper2) -and (OkBiz $delPubAfter)) "paper=$($delPaper2.Code) del=$($delPubAfter.Code)"

    # 删除五个题型
    $delS = Del-Q 0 $idSingle
    $delM = Del-Q 3 $idMulti
    $delJ = Del-Q 2 $idJudge
    $delF = Del-Q 4 $idFill
    $delH = Del-Q 1 $idShort
    T 'C7 删除五种题型均成功' ((OkBiz $delS) -and (OkBiz $delM) -and (OkBiz $delJ) -and (OkBiz $delF) -and (OkBiz $delH)) "codes=$($delS.Code),$($delM.Code),$($delJ.Code),$($delF.Code),$($delH.Code)"
    $allMissing = ((BizErr (Get-Q 0 $idSingle) '题目不存在') -and (BizErr (Get-Q 3 $idMulti) '题目不存在') -and (BizErr (Get-Q 2 $idJudge) '题目不存在') -and (BizErr (Get-Q 4 $idFill) '题目不存在') -and (BizErr (Get-Q 1 $idShort) '题目不存在'))
    T 'C8 删除后 GET 五题均报「题目不存在」' $allMissing 'ok'
    $chDel = Sql "SELECT is_deleted FROM exam_subject_choices WHERE id=$idSingle"
    $idxVis = Sql "SELECT COUNT(*) FROM exam_subjects WHERE type=0 AND subject_id=$idSingle AND is_deleted=0"
    $optVis = Sql "SELECT COUNT(*) FROM exam_subject_option WHERE subject_choices_id=$idSingle AND is_deleted=0"
    T 'C9 删除单选后：题型表逻辑删除、选项可见 0、索引可见 0' ($chDel -eq '1' -and $idxVis -eq '0' -and $optVis -eq '0') "choice=$chDel idx=$idxVis opts=$optVis"

    $delAgain = Del-Q 2 $idJudge
    T 'C10 重复删除同一题：拒绝并提示「题目不存在」（不再静默成功）' (BizErr $delAgain '题目不存在') "code=$($delAgain.Code) msg=$($delAgain.Msg)"
    $delMissing = Del-Q 0 99999999
    T 'C11 删除不存在题：提示「题目不存在」' (BizErr $delMissing '题目不存在') "code=$($delMissing.Code) msg=$($delMissing.Msg)"
    $delBadType = Del-Q 9 1
    T 'C12 删除非法题型 type=9：提示「不支持」' (BizErr $delBadType '不支持') "code=$($delBadType.Code) msg=$($delBadType.Msg)"

    # 删除时题型写错：不能误删同 id 的其它题型/索引
    $idWrong = New-Q @{ type = 0; subjectName = 'P1Q-错题型删除'; answer = 'A'; score = 5; level = 1; options = @(@{ optionName = 'A'; optionContent = '甲' }, @{ optionName = 'B'; optionContent = '乙' }) }
    $delWrong = Del-Q 3 $idWrong
    $gWrong = Get-Q 0 $idWrong
    T 'C13 用错题型删除（单选 id 走多选接口）：拒绝「题目不存在」，原单选仍在' ((BizErr $delWrong '题目不存在') -and (OkBiz $gWrong)) "del=$($delWrong.Code)/$($delWrong.Msg) get=$($gWrong.Code)"
    $delWrongOk = Del-Q 0 $idWrong
    T 'C14 再用正确题型删除：成功' (OkBiz $delWrongOk) "code=$($delWrongOk.Code)"

    # ================================================================ D 权限越权
    Write-Host "`n=== D. 权限与越权 ===" -ForegroundColor Cyan
    $idPerm = New-Q @{ type = 2; subjectName = 'P1Q-权限-判断'; answer = '1'; score = 5; level = 1 }
    $permBody = @{ type = 2; subjectName = 'P1Q-权限-被学生改'; answer = '0'; score = 5; level = 1 }
    $sg = Get-Q 2 $idPerm $student
    $sp = Put-Q 2 $idPerm $permBody $student
    $sd = Del-Q 2 $idPerm $student
    $sc = Req 'POST' "$gw/exam/subject" @{ type = 2; subjectName = 'P1Q-权限-学生新增'; answer = '1' } $student
    $gAfter = Get-Q 2 $idPerm $teacher
    T 'D1 student 查/改/删/增题目全部被拒 code=403（且原题未被改）' ((BizErr $sg '403|无权|权限') -and ($sp.Code -eq 403) -and ($sd.Code -eq 403) -and ($sc.Code -eq 403) -and $gAfter.Data.subjectName -eq 'P1Q-权限-判断' -and $gAfter.Data.answer -eq '1') "get=$($sg.Code) put=$($sp.Code) del=$($sd.Code) post=$($sc.Code)"

    $pgv = Get-Q 2 $idPerm $preview
    $ppv = Put-Q 2 $idPerm $permBody $preview
    $pdv = Del-Q 2 $idPerm $preview
    T 'D2 preview（无角色）查/改/删题目全部被拒 code=403' ($pgv.Code -eq 403 -and $ppv.Code -eq 403 -and $pdv.Code -eq 403) "get=$($pgv.Code) put=$($ppv.Code) del=$($pdv.Code)"

    $ng = Get-Q 2 $idPerm ''
    $np = Put-Q 2 $idPerm $permBody ''
    $nd = Del-Q 2 $idPerm ''
    T 'D3 无 token 查/改/删题目全部 HTTP 401' ($ng.Status -eq 401 -and $np.Status -eq 401 -and $nd.Status -eq 401) "http=$($ng.Status),$($np.Status),$($nd.Status)"

    $ag = Get-Q 2 $idPerm $admin
    $ap = Put-Q 2 $idPerm @{ type = 2; subjectName = 'P1Q-权限-admin改'; answer = '0'; score = 6; level = 2 } $admin
    $gA = Get-Q 2 $idPerm $teacher
    $ad = Del-Q 2 $idPerm $admin
    T 'D4 admin 查/改/删题目均允许（改动生效且可删除）' ((OkBiz $ag) -and (OkBiz $ap) -and (OkBiz $gA) -and $gA.Data.subjectName -eq 'P1Q-权限-admin改' -and $gA.Data.answer -eq '0' -and $gA.Data.score -eq 6 -and (OkBiz $ad)) "get=$($ag.Code) put=$($ap.Code) del=$($ad.Code)"

    # ================================================================ E 编辑后对下游（inner/组卷）生效
    Write-Host "`n=== E. 编辑结果对下游 inner 接口/组卷生效 ===" -ForegroundColor Cyan
    $idChain = New-Q @{
        type = 0; subjectName = 'P1Q-链路-改前'; answer = 'A'; score = 5; level = 1
        options = @(@{ optionName = 'A'; optionContent = '旧甲' }, @{ optionName = 'B'; optionContent = '旧乙' }, @{ optionName = 'C'; optionContent = '旧丙' })
    }
    $putChain = Put-Q 0 $idChain @{
        type = 0; subjectName = 'P1Q-链路-改后'; answer = 'C'; score = 9; level = 3; analysis = '链路新解析'
        options = @(@{ optionName = 'A'; optionContent = '新甲' }, @{ optionName = 'B'; optionContent = '新乙' }, @{ optionName = 'C'; optionContent = '新丙' })
    }
    $inner = Req 'GET' "$qs/inner/question/0/$idChain" $null ''
    T 'E1 编辑后 inner 取题接口返回新题干/答案 C/新选项/新分值' ((OkBiz $putChain) -and (OkBiz $inner) -and $inner.Data.answer -eq 'C' -and $inner.Data.score -eq 9 -and @($inner.Data.options)[2].optionContent -eq '新丙' -and $inner.Data.subjectName -eq 'P1Q-链路-改后') "put=$($putChain.Code) inner=$($inner.Code) ans=$($inner.Data.answer)"

    $pChain = Req 'POST' "$gw/exam/paper" @{ examinationName = 'P1Q-链路卷'; status = 0; durationMinute = 30; maxExamCnt = 0; subjects = @(@{ type = 0; id = $idChain }) } $teacher
    $pChainId = if (OkBiz $pChain) { [long]$pChain.Data } else { 0 }
    $pdChain = Req 'GET' "$gw/exam/paper/$pChainId" $null $teacher
    T 'E2 用编辑后的题组卷：卷面（教师含答案）显示新题干/答案 C/新选项' ($pChainId -gt 0 -and (OkBiz $pdChain) -and @($pdChain.Data.questions).Count -eq 1 -and @($pdChain.Data.questions)[0].subjectName -eq 'P1Q-链路-改后' -and @($pdChain.Data.questions)[0].answer -eq 'C' -and @($pdChain.Data.questions)[0].options[2].optionContent -eq '新丙') "paper=$pChainId q=$(@($pdChain.Data.questions).Count)"
    $pubChain = Req 'POST' "$gw/exam/paper/$pChainId/publish" @{} $teacher
    $pdStu = Req 'GET' "$gw/exam/paper/$pChainId" $null $student
    $stChain = Req 'POST' "$gw/exam/answer/start/$pChainId" $null $student
    $leak = @($stChain.Data.questions | Where-Object { $_.answer -or $_.analysis }).Count
    T 'E3 学生不能直接预览卷面（403）；开始作答拿到的卷面不泄露答案/解析' (($pdStu.Code -eq 403) -and (OkBiz $stChain) -and $leak -eq 0) "preview=$($pdStu.Code) start=$($stChain.Code) leak=$leak"

    # 清理 E 段
    if ($pChainId -gt 0) { Req 'DELETE' "$gw/exam/paper/$pChainId" $null $teacher | Out-Null }
    Del-Q 0 $idChain | Out-Null
} catch {
    T '脚本执行异常' $false "$($_.Exception.Message)"
} finally {
    Clean-Test
}

$left = Sql "SELECT (SELECT COUNT(*) FROM exam_examination WHERE examination_name LIKE 'P1Q-%') + (SELECT COUNT(*) FROM exam_subject_choices WHERE subject_name LIKE 'P1Q-%') + (SELECT COUNT(*) FROM exam_subject_judgement WHERE subject_name LIKE 'P1Q-%') + (SELECT COUNT(*) FROM exam_subject_fill_blank WHERE subject_name LIKE 'P1Q-%') + (SELECT COUNT(*) FROM exam_subject_short_answer WHERE subject_name LIKE 'P1Q-%')"
Write-Host ("`n[CLEAN] 残留 P1Q 测试数据行数 = {0}" -f $left) -ForegroundColor DarkGray

Write-Host ""
Write-Host ("===== P1-4 题库 CRUD/编辑/边界: PASS={0} FAIL={1} =====" -f $pass, $fail) -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Red' })
if ($fail -gt 0) { Write-Host ("FAILED: " + ($bugs -join ' | ')) -ForegroundColor Red; exit 1 }