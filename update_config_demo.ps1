$excel = New-Object -ComObject Excel.Application
$excel.Visible = $false
$workbook = $excel.Workbooks.Open("C:\Users\gubba\OneDrive\Documents\UiPath Agent Challenge\SLA-Sentinel\SLA-Sentinel\Data\Config.xlsx")
$sheet = $workbook.Worksheets.Item("Settings")

$updates = @(
    @("EscalationEmail_Ops", "priyankag82k@gmail.com"),
    @("EscalationEmail_AccountMgr", "priyankag82k@gmail.com"),
    @("EscalationEmail_CarrierLead", "priyankag82k@gmail.com"),
    @("GeminiFlash_APIKey_AssetName", "GeminiFlash_APIKey")
)

foreach ($update in $updates) {
    $rowFound = $false
    for ($i = 2; $i -le 100; $i++) {
        $name = $sheet.Cells.Item($i, 1).Value2
        if ($null -eq $name) {
            # Add if not found
            $sheet.Cells.Item($i, 1).Value2 = $update[0]
            $sheet.Cells.Item($i, 2).Value2 = $update[1]
            $rowFound = $true
            break
        }
        if ($name -eq $update[0]) {
            $sheet.Cells.Item($i, 2).Value2 = $update[1]
            $rowFound = $true
            break
        }
    }
}

$workbook.Save()
$workbook.Close()
$excel.Quit()
Write-Host "Config.xlsx updated successfully."
