$excel = New-Object -ComObject Excel.Application
$excel.Visible = $false
$workbook = $excel.Workbooks.Open("C:\Users\gubba\OneDrive\Documents\UiPath Agent Challenge\SLA-Sentinel\SLA-Sentinel\Data\Config.xlsx")

$sheets = @("Settings", "SLA_Rules", "Client_Tiers")

foreach ($sheetName in $sheets) {
    Write-Host "`n--- Sheet: $sheetName ---"
    $sheet = $workbook.Worksheets.Item($sheetName)
    $lastRow = $sheet.UsedRange.Rows.Count
    $lastCol = $sheet.UsedRange.Columns.Count

    for ($r = 1; $r -le $lastRow; $r++) {
        $line = ""
        for ($c = 1; $r -le $lastRow -and $c -le $lastCol; $c++) {
            $val = $sheet.Cells.Item($r, $c).Value2
            $line += "$val | "
        }
        Write-Host $line
    }
}

$workbook.Close($false)
$excel.Quit()
