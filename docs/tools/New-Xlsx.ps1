# 生成可导入的 xlsx（不依赖 Office / POI / Python）：最小 xlsx（zip + inlineStr）
# 用法：. .\docs\tools\New-Xlsx.ps1; New-Xlsx -Path out.xlsx -Rows @(@('学号','姓名'),@('1','张三'))
Add-Type -AssemblyName System.IO.Compression.FileSystem

function _Esc([string]$s) {
    if ($null -eq $s) { return '' }
    return $s.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;')
}

function _ColName([int]$i) {
    $s = ''
    while ($i -gt 0) {
        $m = ($i - 1) % 26
        $s = [char](65 + $m) + $s
        $i = [int][Math]::Floor(($i - 1) / 26)
    }
    return $s
}

function New-Xlsx {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][object[]]$Rows   # 每行是一个字符串数组；第 1 行是表头
    )
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("xlsx-" + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $tmp '_rels') | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $tmp 'xl\_rels') | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $tmp 'xl\worksheets') | Out-Null
    $utf8 = New-Object Text.UTF8Encoding $false

    $ct = @'
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>
'@
    $rels = @'
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>
'@
    $wb = @'
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Sheet1" sheetId="1" r:id="rId1"/></sheets></workbook>
'@
    $wbr = @'
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/></Relationships>
'@
    [IO.File]::WriteAllText((Join-Path $tmp '[Content_Types].xml'), $ct, $utf8)
    [IO.File]::WriteAllText((Join-Path $tmp '_rels\.rels'), $rels, $utf8)
    [IO.File]::WriteAllText((Join-Path $tmp 'xl\workbook.xml'), $wb, $utf8)
    [IO.File]::WriteAllText((Join-Path $tmp 'xl\_rels\workbook.xml.rels'), $wbr, $utf8)

    $sb = New-Object Text.StringBuilder
    [void]$sb.Append('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    [void]$sb.Append('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>')
    $r = 0
    foreach ($row in $Rows) {
        $r++
        [void]$sb.Append("<row r=""$r"">")
        $c = 0
        foreach ($v in @($row)) {
            $c++
            $ref = (_ColName $c) + $r
            [void]$sb.Append("<c r=""$ref"" t=""inlineStr""><is><t xml:space=""preserve"">" + (_Esc ([string]$v)) + '</t></is></c>')
        }
        [void]$sb.Append('</row>')
    }
    [void]$sb.Append('</sheetData></worksheet>')
    [IO.File]::WriteAllText((Join-Path $tmp 'xl\worksheets\sheet1.xml'), $sb.ToString(), $utf8)

    if (Test-Path $Path) { Remove-Item $Path -Force }
    New-Item -ItemType Directory -Force -Path (Split-Path $Path) | Out-Null
    [IO.Compression.ZipFile]::CreateFromDirectory($tmp, $Path, [IO.Compression.CompressionLevel]::Optimal, $false)
    Remove-Item $tmp -Recurse -Force
    return $Path
}