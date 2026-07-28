<#
.SYNOPSIS
    Queries the Cloudflare DNS records API for a given zone/record name and
    exports the result as a JSON report.

.DESCRIPTION
    PowerShell equivalent of:

        curl -s -X GET \
          "https://api.cloudflare.com/client/v4/zones/<ZONE_ID>/dns_records?name=jmb.natnets.com" \
          -H "Authorization: Bearer <API_TOKEN>" \
          -H "Content-Type: application/json" | python3 -m json.tool | grep '"id"'

.PARAMETER ZoneId
    Cloudflare zone ID.

.PARAMETER ApiToken
    Cloudflare API token (Bearer). Falls back to the CF_API_TOKEN environment
    variable so the token doesn't need to be typed on the command line.

.PARAMETER RecordName
    DNS record name to filter on. Defaults to "jmb.natnets.com".

.PARAMETER OutputPath
    Path of the JSON report to write. Defaults to "./dns_records_report.json".

.EXAMPLE
    .\Get-CloudflareDnsRecords.ps1 -ZoneId <ZONE_ID> -ApiToken <API_TOKEN>

.EXAMPLE
    $env:CF_API_TOKEN = "<API_TOKEN>"
    .\Get-CloudflareDnsRecords.ps1 -ZoneId <ZONE_ID> -RecordName "jmb.natnets.com" -OutputPath report.json
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ZoneId,

    [Parameter(Mandatory = $false)]
    [string]$ApiToken = $env:CF_API_TOKEN,

    [Parameter(Mandatory = $false)]
    [string]$RecordName = "jmb.natnets.com",

    [Parameter(Mandatory = $false)]
    [string]$OutputPath = "./dns_records_report.json"
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($ApiToken)) {
    throw "No API token supplied. Pass -ApiToken or set the CF_API_TOKEN environment variable."
}

$uri = "https://api.cloudflare.com/client/v4/zones/$ZoneId/dns_records?name=$RecordName"

$headers = @{
    "Authorization" = "Bearer $ApiToken"
    "Content-Type"  = "application/json"
}

$response = Invoke-RestMethod -Method Get -Uri $uri -Headers $headers

if (-not $response.success) {
    $errorDetails = $response.errors | ConvertTo-Json -Depth 5
    throw "Cloudflare API request failed: $errorDetails"
}

$report = [pscustomobject]@{
    zone_id      = $ZoneId
    record_name  = $RecordName
    queried_at   = (Get-Date).ToUniversalTime().ToString("o")
    record_count = $response.result.Count
    records      = $response.result | ForEach-Object {
        [pscustomobject]@{
            id      = $_.id
            name    = $_.name
            type    = $_.type
            content = $_.content
            ttl     = $_.ttl
            proxied = $_.proxied
        }
    }
}

$report | ConvertTo-Json -Depth 5 | Out-File -FilePath $OutputPath -Encoding utf8

Write-Host "Report written to $OutputPath"
$report.records | Select-Object -ExpandProperty id
