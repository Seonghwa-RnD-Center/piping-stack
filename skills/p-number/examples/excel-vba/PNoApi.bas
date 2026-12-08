Attribute VB_Name = "PNoApi"
' Look up QW/QB-422 P-No. and Group No. through the company P-No API from Excel.
'
' Import: in the VBA editor (Alt+F11), choose File > Import File and pick this file.
' Save the workbook as .xlsm. Needs Excel 2013 or later on Windows and the company network.
'
' Worksheet function:
'   =PNO(A2)                     P-No. in the latest edition
'   =PNO(A2, "2021")             P-No. in the 2021 edition
'   =PNO(A2, "2021", "group_no") Group No. Other fields: "status", "p_no"
'   For any status other than MATCH or DIRECT, PNO returns the status, such as NOT_FOUND.
'
' Macro PNoFillSelection: select MATERIAL cells in one column and run it. It sends one
' request for all of them and writes status, P-No., and Group No. into the three columns
' to the right of the selection.
Option Explicit

Private Const BASE_URL As String = "http://2PMAI.seonghwa.co.kr:8010"
Private Const DEFAULT_EDITION As String = ""   ' "" means the latest edition

Private Cache As Object

Public Function PNO(ByVal material As String, Optional ByVal edition As String = DEFAULT_EDITION, _
                    Optional ByVal field As String = "p_no") As Variant
    Application.Volatile False
    If Len(Trim$(material)) = 0 Then PNO = "": Exit Function
    If Cache Is Nothing Then Set Cache = CreateObject("Scripting.Dictionary")

    Dim key As String: key = edition & "|" & material
    If Not Cache.Exists(key) Then
        Dim url As String
        url = BASE_URL & "/pno?material=" & WorksheetFunction.EncodeURL(material)
        If Len(edition) > 0 Then url = url & "&edition=" & WorksheetFunction.EncodeURL(edition)
        On Error GoTo Failed
        Cache(key) = ParseResults(HttpSend("GET", url, ""))(0)
        On Error GoTo 0
    End If

    Dim r As Variant: r = Cache(key)
    Select Case LCase$(field)
        Case "status": PNO = r(1)
        Case "group_no": PNO = IIf(IsOk(r(1)), r(3), r(1))
        Case Else: PNO = IIf(IsOk(r(1)), r(2), r(1))
    End Select
    Exit Function
Failed:
    PNO = CVErr(xlErrNA)
End Function

' Clear the cache, for example after the server data changes. Then press Ctrl+Alt+F9.
Public Sub PNoClearCache()
    Set Cache = Nothing
End Sub

Public Sub PNoFillSelection()
    Dim targets As Range: Set targets = Selection.Columns(1).Cells
    Dim materials() As String: ReDim materials(1 To targets.Count)
    Dim i As Long
    For i = 1 To targets.Count
        materials(i) = CStr(targets(i).Value)
    Next i

    Dim body As String: body = "{""materials"":["
    For i = 1 To targets.Count
        body = body & IIf(i > 1, ",", "") & JsonString(materials(i))
    Next i
    body = body & "]"
    If Len(DEFAULT_EDITION) > 0 Then body = body & ",""edition"":" & JsonString(DEFAULT_EDITION)
    body = body & "}"

    Dim results As Variant: results = ParseResults(HttpSend("POST", BASE_URL & "/pno", body))
    For i = 1 To targets.Count
        targets(i).Offset(0, 1).Value = results(i - 1)(1)
        targets(i).Offset(0, 2).Value = results(i - 1)(2)
        targets(i).Offset(0, 3).Value = results(i - 1)(3)
    Next i
End Sub

Private Function IsOk(ByVal status As String) As Boolean
    IsOk = (status = "MATCH" Or status = "DIRECT")
End Function

Private Function HttpSend(ByVal method As String, ByVal url As String, ByVal body As String) As String
    Dim http As Object: Set http = CreateObject("MSXML2.ServerXMLHTTP.6.0")
    http.setTimeouts 5000, 5000, 30000, 30000
    http.Open method, url, False
    http.setRequestHeader "Content-Type", "application/json; charset=utf-8"
    If method = "POST" Then http.Send Utf8Bytes(body) Else http.Send
    If http.Status <> 200 Then Err.Raise vbObjectError + http.Status, "PNoApi", http.responseText
    HttpSend = http.responseText
End Function

' Each result in the response starts with "material", "edition", "status", "p_no", "group_no",
' in that order. Returns an array with one Array(material, status, p_no, group_no) per result.
Private Function ParseResults(ByVal json As String) As Variant
    Dim re As Object: Set re = CreateObject("VBScript.RegExp")
    re.Global = True
    re.Pattern = """material"":""((?:[^""\\]|\\.)*)"",""edition"":""[^""]*"",""status"":""(\w+)""," & _
                 """p_no"":(null|""[^""]*""),""group_no"":(null|""[^""]*"")"
    Dim matches As Object: Set matches = re.Execute(json)
    If matches.Count = 0 Then Err.Raise vbObjectError + 1, "PNoApi", "Unexpected response: " & Left$(json, 200)
    Dim out() As Variant: ReDim out(0 To matches.Count - 1)
    Dim i As Long
    For i = 0 To matches.Count - 1
        With matches(i)
            out(i) = Array(.SubMatches(0), .SubMatches(1), JsonValue(.SubMatches(2)), JsonValue(.SubMatches(3)))
        End With
    Next i
    ParseResults = out
End Function

Private Function JsonValue(ByVal token As String) As String
    If token = "null" Then JsonValue = "" Else JsonValue = Mid$(token, 2, Len(token) - 2)
End Function

Private Function JsonString(ByVal s As String) As String
    s = Replace(s, "\", "\\")
    s = Replace(s, """", "\""")
    JsonString = """" & s & """"
End Function

Private Function Utf8Bytes(ByVal s As String) As Byte()
    Dim stream As Object: Set stream = CreateObject("ADODB.Stream")
    stream.Type = 2: stream.Charset = "utf-8": stream.Open
    stream.WriteText s
    stream.Position = 0: stream.Type = 1: stream.Position = 3   ' skip the BOM
    Utf8Bytes = stream.Read
    stream.Close
End Function
