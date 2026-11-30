# Local Windows PowerShell 7 helper. No build, workflow dispatch or secret readback.
# Use a freshly downloaded App Store Connect profile for the existing Xprinter app.
# Default read-only; -UpdateSecret explicitly replaces only the repository profile secret.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ProfilePath,
    [switch]$UpdateSecret
)
$ErrorActionPreference = 'Stop'
$repo = 'nhattranlaz/iPhone-Xprinter-Hotspot-Lab'
$bundle = 'com.nhattranlaz.xprinterhotspotlab'
$expectedCert = 'CE80ECAB89242EB0FCF9BA82B35738176CC662A6'
function Require([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw "BLOCKED: $Message" }
}
function Read-Node($Dict, [string]$Key) {
    $matches = @($Dict.SelectNodes('./key') | Where-Object { $_.InnerText -ceq $Key })
    if ($matches.Count -ne 1) { return $null }
    return $matches[0].SelectSingleNode('following-sibling::*[1]')
}
$bytes = [System.IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $ProfilePath).ProviderPath)
Add-Type -AssemblyName System.Security.Cryptography.Pkcs
$cms = [System.Security.Cryptography.Pkcs.SignedCms]::new()
$cms.Decode($bytes)
# Cryptographic integrity only; not Apple certificate trust-chain verification.
$cms.CheckSignature($true)
$settings = [System.Xml.XmlReaderSettings]::new()
$settings.DtdProcessing = [System.Xml.DtdProcessing]::Ignore
$settings.XmlResolver = $null
$stream = [System.IO.MemoryStream]::new($cms.ContentInfo.Content)
$reader = [System.Xml.XmlReader]::Create($stream,$settings)
try {
    $xml = [System.Xml.XmlDocument]::new()
    $xml.XmlResolver = $null
    $xml.Load($reader)
} finally { $reader.Dispose(); $stream.Dispose() }
$top = $xml.SelectSingleNode('/plist/dict')
Require ($null -ne $top) 'Expected a decoded XML profile.'
$ent = Read-Node $top 'Entitlements'
Require ($null -ne $ent -and $ent.LocalName -ceq 'dict') 'Missing entitlements.'
$team = Read-Node $top 'TeamIdentifier'
Require ($null -ne $team -and $team.LocalName -ceq 'array' -and @($team.SelectNodes('./string')).Count -eq 1) 'Invalid team.'
$teamID = $team.SelectSingleNode('./string').InnerText
Require ($teamID -cmatch '^[A-Z0-9]{10}$') 'Invalid team format.'
$app = Read-Node $ent 'application-identifier'
$entTeam = Read-Node $ent 'com.apple.developer.team-identifier'
Require ($null -ne $app -and $app.InnerText -ceq "$teamID.$bundle" -and $null -ne $entTeam -and $entTeam.InnerText -ceq $teamID) 'Wrong App ID or team.'
$multicast = Read-Node $ent 'com.apple.developer.networking.multicast'
Require ($null -ne $multicast -and $multicast.LocalName -ceq 'true') 'Multicast entitlement missing. Do not replace secret.'
$debug = Read-Node $ent 'get-task-allow'
Require ($null -ne $debug -and $debug.LocalName -ceq 'false') 'Not a distribution profile.'
Require ($null -eq (Read-Node $top 'ProvisionedDevices')) 'Not App Store distribution.'
$allDevices = Read-Node $top 'ProvisionsAllDevices'
Require ($null -eq $allDevices -or $allDevices.LocalName -ceq 'false') 'Not App Store distribution.'
$platform = Read-Node $top 'Platform'
Require ($null -ne $platform -and @($platform.SelectNodes('./string') | Where-Object { $_.InnerText -ceq 'iOS' }).Count -gt 0) 'Not iOS profile.'
$expires = Read-Node $top 'ExpirationDate'
Require ($null -ne $expires -and $expires.LocalName -ceq 'date') 'Missing expiration.'
Require ([DateTimeOffset]::Parse($expires.InnerText) -gt [DateTimeOffset]::UtcNow) 'Profile expired.'
$certs = Read-Node $top 'DeveloperCertificates'
Require ($null -ne $certs -and $certs.LocalName -ceq 'array') 'Missing distribution certificate.'
$certMatch = $false
foreach ($node in $certs.SelectNodes('./data')) {
    $der = [Convert]::FromBase64String($node.InnerText)
    $digest = [Convert]::ToHexString([System.Security.Cryptography.SHA1]::HashData($der))
    if ($digest -ceq $expectedCert) { $certMatch = $true }
}
Require $certMatch 'Profile does not include the distribution certificate observed in the last signing run.'
Write-Host 'PASS: exact app, iOS distribution, multicast, expiration, prior distribution certificate and CMS integrity.'
if ($UpdateSecret) {
    Get-Command gh -ErrorAction Stop | Out-Null
    # Pass via stdin, never command-line argument, stdout, clipboard or tracked file.
    [Convert]::ToBase64String($bytes) | gh secret set APPLE_PROVISIONING_PROFILE_BASE64 --repo $repo --app actions
    Require ($LASTEXITCODE -eq 0) 'GitHub secret update failed.'
    Write-Host 'PASS: profile secret update accepted by GitHub. No workflow started.'
} else {
    Write-Host 'Read-only check. No secret changed.'
}
