Sub FormatRiskRows(SheetName As String)
    On Error Resume Next
    Dim ws As Worksheet
    Set ws = ThisWorkbook.Sheets(SheetName)
    Dim lastRow As Long
    lastRow = ws.Cells(ws.Rows.Count, "A").End(xlUp).Row
    
    Dim riskCol As Long
    riskCol = 0
    Dim i As Long
    For i = 1 To ws.Cells(1, ws.Columns.Count).End(xlToLeft).Column
        If ws.Cells(1, i).Value = "Risk_Pct" Then
            riskCol = i
            Exit For
        End If
    Next i
    
    If riskCol = 0 Then Exit Sub
    
    Dim r As Long
    Dim riskVal As Variant
    For r = 2 To lastRow
        riskVal = ws.Cells(r, riskCol).Value
        If IsNumeric(riskVal) Then
            If riskVal >= 70 Then
                ws.Rows(r).Interior.Color = RGB(255, 0, 0) ' Red
            ElseIf riskVal >= 40 Then
                ws.Rows(r).Interior.Color = RGB(255, 165, 0) ' Orange
            Else
                ws.Rows(r).Interior.Color = RGB(0, 255, 0) ' Green
            End If
        End If
    Next r
End Sub
