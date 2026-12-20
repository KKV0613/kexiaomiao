# Split sg-exam init.sql into three schema scripts (line based, ASCII only)
# Generated scripts are NON-DESTRUCTIVE and idempotent: no DROP TABLE, CREATE TABLE IF NOT EXISTS, INSERT IGNORE.
$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path $PSScriptRoot -Parent
$source = Join-Path (Split-Path $projectRoot -Parent) 'sg-exam\config-repo\mysql\init.sql'
$outDir = $PSScriptRoot

if (-not (Test-Path $source)) { throw "source not found: $source" }

$lines = Get-Content -LiteralPath $source -Encoding UTF8 -ReadCount 0

$courseTables = @(
    'exam_course', 'exam_course_chapter', 'exam_course_evaluate',
    'exam_course_knowledge_point', 'exam_course_member', 'exam_course_section'
)

$blocks = @{}
$order = New-Object System.Collections.ArrayList
$current = $null
$buf = New-Object System.Collections.ArrayList

foreach ($line in $lines) {
    if ($line -match '^--\s*Table structure for\s+`?(?<name>[A-Za-z0-9_]+)`?\s*$') {
        if ($current) { $blocks[$current] = @($buf) }
        $current = $Matches['name']
        [void]$order.Add($current)
        $buf = New-Object System.Collections.ArrayList
        [void]$buf.Add($line)
        continue
    }
    if ($line -match '^SET FOREIGN_KEY_CHECKS = 1;') { break }
    if ($current) { [void]$buf.Add($line) }
}
if ($current) { $blocks[$current] = @($buf) }

Write-Host ("table blocks parsed: " + $order.Count)

$groups = @{ 'kxm_system' = New-Object System.Collections.ArrayList
             'kxm_course' = New-Object System.Collections.ArrayList
             'kxm_exam'   = New-Object System.Collections.ArrayList }

foreach ($name in $order) {
    if ($courseTables -contains $name) {
        $db = 'kxm_course'
    } elseif ($name -like 'sys_*' -or $name -like 'gen_table*' -or $name -eq 'operation_banner' -or $name -eq 'shedlock') {
        $db = 'kxm_system'
    } else {
        $db = 'kxm_exam'
    }
    [void]$groups[$db].Add($name)
}

foreach ($db in @('kxm_system', 'kxm_course', 'kxm_exam')) {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("-- kexiaomiao $db schema (generated from sg-exam init.sql; non-destructive idempotent)")
    [void]$sb.AppendLine("CREATE DATABASE IF NOT EXISTS $db DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;")
    [void]$sb.AppendLine("USE $db;")
    [void]$sb.AppendLine("SET NAMES utf8mb4;")
    [void]$sb.AppendLine("SET FOREIGN_KEY_CHECKS = 0;")
    [void]$sb.AppendLine()
    foreach ($name in $groups[$db]) {
        foreach ($l in $blocks[$name]) {
            $t = $l
            # Keep existing data on re-run: never drop tables
            if ($t -match '^\s*DROP TABLE\s+IF EXISTS') { continue }
            # Create only when missing; existing table holds user data (and patch-added columns)
            $t = [regex]::Replace($t, '^\s*CREATE TABLE\s+`', 'CREATE TABLE IF NOT EXISTS `')
            # Seed rows must not fail on duplicate primary keys and must not overwrite existing rows
            $t = [regex]::Replace($t, '^\s*INSERT INTO\s+`', 'INSERT IGNORE INTO `')
            [void]$sb.AppendLine($t)
        }
    }
    [void]$sb.AppendLine("SET FOREIGN_KEY_CHECKS = 1;")

    $path = Join-Path $outDir ($db + '.sql')
    [IO.File]::WriteAllText($path, $sb.ToString(), (New-Object Text.UTF8Encoding($false)))
    Write-Host ("{0} : {1} tables -> {2}" -f $db, $groups[$db].Count, $path)
}