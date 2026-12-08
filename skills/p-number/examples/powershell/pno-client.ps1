# Look up QW/QB-422 P-No. and Group No. through the company P-No API.
#   .\pno-client.ps1 -Materials A106-B, "SA182-F11 CL.2" -Edition 2021
# Works in Windows PowerShell 5.1 and PowerShell 7. Set WELD_PNO_API_URL to use another server.
param(
    [Parameter(Mandatory)][string[]]$Materials,
    [string]$Edition
)
$ErrorActionPreference = "Stop"
$BaseUrl = if ($env:WELD_PNO_API_URL) { $env:WELD_PNO_API_URL } else { "http://2PMAI.seonghwa.co.kr:8010" }

$body = @{ materials = $Materials }
if ($Edition) { $body.edition = $Edition }
$json = ConvertTo-Json $body -Compress
$answer = Invoke-RestMethod -Method Post -Uri "$BaseUrl/pno" -ContentType "application/json; charset=utf-8" `
    -Body ([Text.Encoding]::UTF8.GetBytes($json))

Write-Host "edition $($answer.edition) ($($answer.source.tag) @ $($answer.source.commit_sha.Substring(0, 7)))"
$answer.results | Select-Object material, status, p_no, group_no | Format-Table -AutoSize
