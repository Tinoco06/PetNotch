<#
.SYNOPSIS
    Makes what users download: the installer, the portable package, and their checksums.
.DESCRIPTION
    Signs the programs only when these variables have a certificate. They never belong in the repository.
      PETNOTCH_CERTIFICATE            a .pfx file, in base 64
      PETNOTCH_CERTIFICATE_PASSWORD   its password
.PARAMETER SkipPublish
    Uses what scripts\publish.ps1 left in artifacts\publish.
#>
[CmdletBinding()]
param(
    [ValidateSet('x64', 'arm64')][string]$Architecture = 'x64',
    [string]$Version,
    [switch]$SkipPublish
)

. "$PSScriptRoot\common.ps1"
$TimestampServer = 'http://timestamp.digicert.com'

$inno = Find-InnoSetup
if (-not $inno) { throw 'Inno Setup 6 was not found. Install it with: winget install JRSoftware.InnoSetup' }

$published = "$Artifacts\publish\$Architecture"
if (-not $SkipPublish) { & "$PSScriptRoot\publish.ps1" -Architecture $Architecture -Version $Version }
if (-not (Test-Path "$published\PetNotch.exe")) { throw "There is no program in $published. Run it without -SkipPublish." }
# The rest of the version is the commit, which only matters inside the program.
$Version = (Get-Item "$published\PetNotch.exe").VersionInfo.ProductVersion -replace '\+.*'

function Get-Certificate {
    if (-not $env:PETNOTCH_CERTIFICATE) { return }
    [Security.Cryptography.X509Certificates.X509Certificate2]::new([Convert]::FromBase64String($env:PETNOTCH_CERTIFICATE), $env:PETNOTCH_CERTIFICATE_PASSWORD)
}

function Add-Signature($Certificate, [string[]]$Files) {
    foreach ($file in $Files) {
        $signature = Set-AuthenticodeSignature $file $Certificate -HashAlgorithm SHA256 -TimestampServer $TimestampServer
        if ($signature.Status -ne 'Valid') { throw "$file could not be signed: $($signature.StatusMessage)" }
    }
}

# With a portable.txt beside it, the program saves everything in its own folder.
function New-PortablePackage([string]$Target) {
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    Remove-Item $Target -ErrorAction SilentlyContinue
    $package = [IO.Compression.ZipFile]::Open($Target, 'Create')
    try {
        foreach ($file in Get-ChildItem $published -Recurse -File) {
            $name = 'PetNotch' + $file.FullName.Substring($published.Length).Replace('\', '/')
            $null = [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($package, $file.FullName, $name, 'Optimal')
        }
        $marker = [IO.StreamWriter]::new($package.CreateEntry('PetNotch/portable.txt').Open())
        $marker.Write('PetNotch keeps its settings in the Data folder while this file is here.')
        $marker.Dispose()
    }
    finally { $package.Dispose() }
}

$packages = "$Artifacts\packages"
$setup = "$packages\PetNotch-Setup-$Architecture.exe"
$null = New-Item $packages -ItemType Directory -Force

$certificate = Get-Certificate
if ($certificate) { Add-Signature $certificate (Get-ChildItem $published -Filter 'PetNotch*' | Where-Object Extension -In '.exe', '.dll').FullName }

Invoke-Tool $inno @('/Q', "/DVersion=$Version", "/DArchitecture=$Architecture", "/DSource=$published", "/DOutput=$packages", "$Root\installer\PetNotch.iss")
if ($certificate) { Add-Signature $certificate $setup }
New-PortablePackage "$packages\PetNotch-Portable-$Architecture.zip"

Get-ChildItem $packages -Exclude SHA256SUMS.txt | Get-FileHash -Algorithm SHA256 |
    ForEach-Object { "$($_.Hash.ToLowerInvariant())  $(Split-Path $_.Path -Leaf)" } | Set-Content "$packages\SHA256SUMS.txt" -Encoding ASCII

if (-not $certificate) { Write-Host 'The packages are not signed: there is no certificate.' }
Get-ChildItem $packages | Format-Table Name, @{ Name = 'MB'; Expression = { [Math]::Round($_.Length / 1MB, 1) } } | Out-Host
