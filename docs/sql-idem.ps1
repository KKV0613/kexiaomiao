# P1-5 SQL idempotency acceptance (runs ONLY against temporary databases kxm_idem_*)
$ErrorActionPreference = 'Stop'
if (Test-Path variable:PSNativeCommandUseErrorActionPreference) { $PSNativeCommandUseErrorActionPreference = $false }

$root = Split-Path $PSScriptRoot -Parent
$sqlDir = Join-Path $root 'sql'
$work = Join-Path $env:TEMP 'kxm-sql-idem'
$mysql = 'D:\mysql\mysql-9.3.0-winx64\bin\mysql.exe'
$env:MYSQL_PWD = '12345'
$dbs = @('kxm_idem_system', 'kxm_idem_course', 'kxm_idem_exam')
$initFiles = @('kxm_system.sql', 'kxm_course.sql', 'kxm_exam.sql')
$patchFiles = @('p1-schema-patch.sql', 'p3-answer-unique.sql', 'alter-auto-increment.sql', 'p0-preview-menu-trim.sql', 'role-seed.sql', 'p1-2-record-unique.sql')
$script:pass = 0; $script:fail = 0; $script:fails = @()

function Check([string]$name, [bool]$ok, [string]$detail = '') {
    if ($ok) { $script:pass++; Write-Host "PASS $name" }
    else { $script:fail++; $script:fails += $name; Write-Host "FAIL $name  $detail" }
}

function Mq([string]$db, [string]$sql) {
    $a = @('-uroot', '--default-character-set=utf8mb4', '-N', '-B')
    if ($db) { $a += $db }
    $a += @('-e', $sql)
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = (& $mysql @a 2>&1 | ForEach-Object { "$_" }) -join "`n"
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $prev }
    return @{ code = $code; out = $out }
}

function RunFile([string]$path) {
    $p = $path.Replace('\', '/')
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = (& $mysql -uroot --default-character-set=utf8mb4 -e "source $p" 2>&1 | ForEach-Object { "$_" }) -join "`n"
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $prev }
    return @{ code = $code; out = $out }
}

function OneInt([string]$db, [string]$sql) {
    $r = Mq $db $sql
    $nums = @($r.out -split "`r?`n" | Where-Object { $_ -match '^\s*-?\d+\s*$' })
    if ($nums.Count -eq 0) { return -999 }
    return [long]($nums[0].Trim())
}

function DbRows([string]$db) {
    $r = Mq $null "SELECT table_name FROM information_schema.tables WHERE table_schema='$db' AND table_type='BASE TABLE' ORDER BY table_name"
    $tables = @($r.out -split "`r?`n" | Where-Object { $_ -match '^[A-Za-z0-9_]+$' })
    [long]$sum = 0
    foreach ($t in $tables) { $sum += (OneInt $db "SELECT COUNT(*) FROM ``$t``") }
    return $sum
}

function Cleanup() {
    foreach ($d in $dbs) { Mq $null "DROP DATABASE IF EXISTS $d" | Out-Null }
}

try {
    # 0) prepare ASCII-path copies with temp database names
    if (Test-Path $work) { Remove-Item -Recurse -Force $work }
    New-Item -ItemType Directory -Path $work | Out-Null
    foreach ($f in ($initFiles + $patchFiles)) {
        $txt = [IO.File]::ReadAllText((Join-Path $sqlDir $f), [Text.Encoding]::UTF8)
        $txt = [regex]::Replace($txt, '\bkxm_system\b', 'kxm_idem_system')
        $txt = [regex]::Replace($txt, '\bkxm_course\b', 'kxm_idem_course')
        $txt = [regex]::Replace($txt, '\bkxm_exam\b', 'kxm_idem_exam')
        [IO.File]::WriteAllText((Join-Path $work $f), $txt, (New-Object Text.UTF8Encoding($false)))
    }
    Write-Host "== temp SQL dir: $work"

    # 1) static checks on init scripts
    foreach ($f in $initFiles) {
        $c = [IO.File]::ReadAllText((Join-Path $work $f), [Text.Encoding]::UTF8)
        $hasDrop = [regex]::IsMatch($c, '(?m)^\s*DROP TABLE')
        $plainCreate = [regex]::IsMatch($c, '(?m)^\s*CREATE TABLE `')
        $plainInsert = [regex]::IsMatch($c, '(?m)^\s*INSERT INTO `')
        Check "static:$f no DROP / CREATE IF NOT EXISTS / INSERT IGNORE" ((-not $hasDrop) -and (-not $plainCreate) -and (-not $plainInsert)) "DROP=$hasDrop plainCreate=$plainCreate plainInsert=$plainInsert"
    }

    Cleanup

    # 2) init run 1 on clean temp databases
    foreach ($f in $initFiles) {
        $r = RunFile (Join-Path $work $f)
        Check "init#1 $f exit=0 no ERROR" (($r.code -eq 0) -and ($r.out -notmatch 'ERROR')) "exit=$($r.code) out=$($r.out)"
    }
    $mk = Mq 'kxm_idem_system' "INSERT INTO sys_role (id, role_name, role_code, role_desc, tenant_code) VALUES (9999, 'idem-marker', 'role_idem_marker', 'marker', 'gitee')"
    Check "marker inserted into sys_role id=9999" ($mk.code -eq 0) $mk.out
    $c1 = @{}; foreach ($d in $dbs) { $c1[$d] = DbRows $d }

    # 3) init run 2 & 3: must keep marker, keep row counts, exit 0
    foreach ($round in 2, 3) {
        foreach ($f in $initFiles) {
            $r = RunFile (Join-Path $work $f)
            Check "init#$round $f exit=0 no ERROR" (($r.code -eq 0) -and ($r.out -notmatch 'ERROR')) "exit=$($r.code) out=$($r.out)"
        }
        Check "init#$round marker still present" ((OneInt 'kxm_idem_system' "SELECT COUNT(*) FROM sys_role WHERE id=9999") -eq 1)
        foreach ($d in $dbs) {
            $now = DbRows $d
            Check "init#$round rows unchanged in $d" ($now -eq $c1[$d]) "before=$($c1[$d]) after=$now"
        }
    }

    # 4) patches run 1
    foreach ($f in $patchFiles) {
        $r = RunFile (Join-Path $work $f)
        Check "patch#1 $f exit=0 no ERROR" (($r.code -eq 0) -and ($r.out -notmatch 'ERROR')) "exit=$($r.code) out=$($r.out)"
    }
    $cp1 = @{}; foreach ($d in $dbs) { $cp1[$d] = DbRows $d }

    # 5) patches run 2: no error, no row count change, marker intact
    foreach ($f in $patchFiles) {
        $r = RunFile (Join-Path $work $f)
        Check "patch#2 $f exit=0 no ERROR" (($r.code -eq 0) -and ($r.out -notmatch 'ERROR')) "exit=$($r.code) out=$($r.out)"
    }
    foreach ($d in $dbs) {
        $now = DbRows $d
        Check "patch#2 rows unchanged in $d" ($now -eq $cp1[$d]) "before=$($cp1[$d]) after=$now"
    }
    Check "patch#2 marker still present" ((OneInt 'kxm_idem_system' "SELECT COUNT(*) FROM sys_role WHERE id=9999") -eq 1)

    # 6) final schema assertions
    Check "column subject_type exists" ((OneInt 'kxm_idem_exam' "SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA='kxm_idem_exam' AND TABLE_NAME='exam_examination_subject' AND COLUMN_NAME='subject_type'") -eq 1)
    Check "column active_key exists" ((OneInt 'kxm_idem_exam' "SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA='kxm_idem_exam' AND TABLE_NAME='exam_examination_record' AND COLUMN_NAME='active_key'") -eq 1)
    Check "index uk_active_user_exam exists" ((OneInt 'kxm_idem_exam' "SELECT COUNT(DISTINCT INDEX_NAME) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA='kxm_idem_exam' AND TABLE_NAME='exam_examination_record' AND INDEX_NAME='uk_active_user_exam'") -eq 1)
    Check "index uk_record_sub_type exists" ((OneInt 'kxm_idem_exam' "SELECT COUNT(DISTINCT INDEX_NAME) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA='kxm_idem_exam' AND TABLE_NAME='exam_answer' AND INDEX_NAME='uk_record_sub_type'") -eq 1)
    Check "index uk_record_sub absent" ((OneInt 'kxm_idem_exam' "SELECT COUNT(DISTINCT INDEX_NAME) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA='kxm_idem_exam' AND TABLE_NAME='exam_answer' AND INDEX_NAME='uk_record_sub'") -eq 0)
    Check "index idx_record_sub_id absent" ((OneInt 'kxm_idem_exam' "SELECT COUNT(DISTINCT INDEX_NAME) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA='kxm_idem_exam' AND TABLE_NAME='exam_answer' AND INDEX_NAME='idx_record_sub_id'") -eq 0)
    $ai = OneInt 'kxm_idem_exam' "SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA='kxm_idem_exam' AND COLUMN_NAME='id' AND EXTRA LIKE '%auto_increment%' AND TABLE_NAME IN ('exam_pictures','exam_subject_choices','exam_subject_fill_blank','exam_subject_judgement','exam_subject_material','exam_subject_short_answer')"
    $ais = OneInt 'kxm_idem_system' "SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA='kxm_idem_system' AND COLUMN_NAME='id' AND EXTRA LIKE '%auto_increment%' AND TABLE_NAME IN ('sys_feedback','sys_news','sys_student')"
    Check "9 base tables have auto_increment id" (($ai + $ais) -eq 9) "exam=$ai system=$ais"
    Check "preview role menu trimmed (no extra active menus)" ((OneInt 'kxm_idem_system' "SELECT COUNT(*) FROM sys_role_menu WHERE role_id=2 AND is_deleted=0 AND menu_id NOT IN (1,2,28,29,33,50,60)") -eq 0)

    # 7) re-run init AFTER patches: must not drop tables / lose patched columns / reset counts
    foreach ($f in $initFiles) {
        $r = RunFile (Join-Path $work $f)
        Check "init#4-after-patch $f exit=0 no ERROR" (($r.code -eq 0) -and ($r.out -notmatch 'ERROR')) "exit=$($r.code) out=$($r.out)"
    }
    Check "init#4 marker still present" ((OneInt 'kxm_idem_system' "SELECT COUNT(*) FROM sys_role WHERE id=9999") -eq 1)
    Check "init#4 column subject_type still exists" ((OneInt 'kxm_idem_exam' "SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA='kxm_idem_exam' AND TABLE_NAME='exam_examination_subject' AND COLUMN_NAME='subject_type'") -eq 1)
    Check "init#4 column active_key still exists" ((OneInt 'kxm_idem_exam' "SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA='kxm_idem_exam' AND TABLE_NAME='exam_examination_record' AND COLUMN_NAME='active_key'") -eq 1)
    Check "init#4 index uk_record_sub_type still exists" ((OneInt 'kxm_idem_exam' "SELECT COUNT(DISTINCT INDEX_NAME) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA='kxm_idem_exam' AND TABLE_NAME='exam_answer' AND INDEX_NAME='uk_record_sub_type'") -eq 1)
    foreach ($d in $dbs) {
        $now = DbRows $d
        Check "init#4 rows unchanged in $d" ($now -eq $cp1[$d]) "before=$($cp1[$d]) after=$now"
    }

    # 8) patches run 3 after re-init: still idempotent
    foreach ($f in $patchFiles) {
        $r = RunFile (Join-Path $work $f)
        Check "patch#3 $f exit=0 no ERROR" (($r.code -eq 0) -and ($r.out -notmatch 'ERROR')) "exit=$($r.code) out=$($r.out)"
    }
    foreach ($d in $dbs) {
        $now = DbRows $d
        Check "patch#3 rows unchanged in $d" ($now -eq $cp1[$d]) "before=$($cp1[$d]) after=$now"
    }
    Check "patch#3 marker still present" ((OneInt 'kxm_idem_system' "SELECT COUNT(*) FROM sys_role WHERE id=9999") -eq 1)
    Check "patch#3 index uk_record_sub_type still exists" ((OneInt 'kxm_idem_exam' "SELECT COUNT(DISTINCT INDEX_NAME) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA='kxm_idem_exam' AND TABLE_NAME='exam_answer' AND INDEX_NAME='uk_record_sub_type'") -eq 1)
    Check "patch#3 index uk_record_sub still absent" ((OneInt 'kxm_idem_exam' "SELECT COUNT(DISTINCT INDEX_NAME) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA='kxm_idem_exam' AND TABLE_NAME='exam_answer' AND INDEX_NAME='uk_record_sub'") -eq 0)
    Check "patch#3 column subject_type still exists" ((OneInt 'kxm_idem_exam' "SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA='kxm_idem_exam' AND TABLE_NAME='exam_examination_subject' AND COLUMN_NAME='subject_type'") -eq 1)

    # 9) uniqueness behavior: identity is (exam_record_id, subject_id, type)
    $ins1 = Mq 'kxm_idem_exam' "INSERT INTO exam_answer (exam_record_id, subject_id, type, creator, tenant_code) VALUES (999999, 888888, 0, 'idem', 'gitee')"
    $ins2 = Mq 'kxm_idem_exam' "INSERT INTO exam_answer (exam_record_id, subject_id, type, creator, tenant_code) VALUES (999999, 888888, 0, 'idem', 'gitee')"
    $ins2b = Mq 'kxm_idem_exam' "INSERT INTO exam_answer (exam_record_id, subject_id, type, creator, tenant_code) VALUES (999999, 888888, 1, 'idem', 'gitee')"
    $ins3 = Mq 'kxm_idem_exam' "INSERT INTO exam_answer (exam_record_id, subject_id, type, creator, tenant_code) VALUES (999999, 888889, 0, 'idem', 'gitee')"
    Check "uk_record_sub_type: first answer insert ok" ($ins1.code -eq 0) $ins1.out
    Check "uk_record_sub_type: duplicate same subject+type rejected" (($ins2.code -ne 0) -and ($ins2.out -match 'Duplicate')) "exit=$($ins2.code) out=$($ins2.out)"
    Check "uk_record_sub_type: same subject different type allowed" ($ins2b.code -eq 0) $ins2b.out
    Check "uk_record_sub_type: different subject insert ok" ($ins3.code -eq 0) $ins3.out
}
finally {
    Cleanup
    if (Test-Path $work) { Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue }
}

Write-Host ("SUMMARY PASS={0} FAIL={1}" -f $script:pass, $script:fail)
if ($script:fail -gt 0) { Write-Host ("FAILED: " + ($script:fails -join ', ')); exit 1 }
exit 0