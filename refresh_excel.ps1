# Windows desktop Excel. Refresh a NEW copy of the fixed-period workbook.
param([switch]$MySql)
$ErrorActionPreference = "Stop"
$folder = Join-Path $PSScriptRoot "build"
if ($MySql) { $folder = Join-Path $folder "mysql" }
$source = Join-Path $PSScriptRoot "outputs\Olist_Analysis.xlsx"
$target = Join-Path $folder ("Analysis-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".xlsx")
$data = Get-Content -Raw -Encoding UTF8 (Join-Path $folder "reports.json") | ConvertFrom-Json
$map = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot "docs\refresh_map.json") | ConvertFrom-Json
if (Test-Path $target) { throw "That copy exists. Try again in a second." }
$excel = $null
$book = $null
function Set-ReportValue($Cell, $Value) {
    if ($null -eq $Value) { $Cell.ClearContents() | Out-Null }
    elseif ($Value -is [string]) {
        $Cell.NumberFormat = "@"
        $Cell.Value2 = [string]$Value
    } else { $Cell.Value2 = [double]$Value }
}
try {
    $excel = New-Object -ComObject Excel.Application
    $excel.Visible = $false
    $excel.DisplayAlerts = $false
    $book = $excel.Workbooks.Open($source,0,$true)
    foreach ($entry in $map) {
        $name,$key,$top,$left,$height,$width = $entry
        $sheet = $book.Worksheets.Item([string]$name)
        $rows = @($data.$key)
        if ($rows.Count -ne $height) { throw "Unexpected number of $key rows. Use the documented Olist release." }
        for ($i = 0; $i -lt $height; $i++) {
            $props = @($rows[$i].PSObject.Properties)
            if ($props.Count -ne $width) { throw "Unexpected columns in $key." }
            for ($j = 0; $j -lt $width; $j++) {
                $cell = $sheet.Cells.Item([int]($top + $i),[int]($left + $j))
                Set-ReportValue $cell $props[$j].Value
            }
        }
    }
    $cohort = $book.Worksheets.Item("Cohorts")
    $labels = @($data.cohorts | Where-Object { $_.month_age -eq 0 } | ForEach-Object { $_.cohort })
    if ($labels.Count -ne 19 -or $data.cohorts.Count -ne 190) { throw "Expected 19 cohorts and 190 observed cells." }
    foreach ($r in $data.cohorts) {
        $i = [array]::IndexOf($labels,$r.cohort) + 8
        if ($i -lt 8 -or $r.month_age -gt 18) { throw "Cohort outside template" }
        if ($r.month_age -eq 0) {
            Set-ReportValue ($cohort.Cells.Item($i,2)) $r.cohort
            Set-ReportValue ($cohort.Cells.Item($i,3)) $r.buyers
        }
        Set-ReportValue ($cohort.Cells.Item($i,([int]$r.month_age + 4))) $r.retention
    }
    $book.RefreshAll()
    $excel.CalculateFull()
    $dash = $book.Worksheets.Item("Dashboard")
    if ([math]::Abs($dash.Range("B8").Value2 - $data.summary[0].sales_usd) -gt 0.005) { throw "Sales mismatch." }
    $pivot = $book.Worksheets.Item("Pivots")
    if ($pivot.Range("F36").Value2 -ne $data.summary[0].order_count) { throw "Order count mismatch." }
    if ([math]::Abs($pivot.Range("L36").Value2 - $data.summary[0].sales_usd) -gt 0.005) { throw "Pivot sales mismatch." }
    $book.SaveAs($target,51)
    Write-Host "Saved $target"
} finally {
    if ($null -ne $book) { $book.Close($false) }
    if ($null -ne $excel) { $excel.Quit() }
    $book=$null
    $excel=$null
    [GC]::Collect()
    [GC]::WaitForPendingFinalizers()
}
