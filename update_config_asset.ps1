$excel = New-Object -ComObject Excel.Application
$excel.Visible = $false
$workbook = $excel.Workbooks.Open("C:\Users\gubba\OneDrive\Documents\UiPath Agent Challenge\SLA-Sentinel\SLA-Sentinel\Data\Config.xlsx")
$sheet = $workbook.Worksheets.Item("Settings")

# Find the row with Name "GeminiFlash_APIKey"
$rowFound = $false
for ($i = 2; $i -le 100; $i++) {
    if ($sheet.Cells.Item($i, 1).Value2 -eq "GeminiFlash_APIKey") {
        $sheet.Cells.Item($i, 1).Value2 = "GeminiFlash_APIKey_AssetName"
        $sheet.Cells.Item($i, 2).Value2 = "GeminiFlash_APIKey"
        $rowFound = $true
        break
    }
}

if (-not $rowFound) {
    Write-Host "GeminiFlash_APIKey row not found. Checking if it's already renamed..."
}

$workbook.Save()
$workbook.Close()
$excel.Quit()
Write-Host "Config.xlsx updated successfully."
