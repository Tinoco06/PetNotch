<#
.SYNOPSIS
    Checks that this computer can build PetNotch, and gets the packages it needs.
.PARAMETER InstallSdk
    Installs the .NET SDK for the current user when it is missing, with the official script of Microsoft.
.EXAMPLE
    scripts\setup.ps1 -InstallSdk
#>
[CmdletBinding()]
param([switch]$InstallSdk)

. "$PSScriptRoot\common.ps1"

$OldestBuild = 19041
$build = [Environment]::OSVersion.Version.Build
if ($build -lt $OldestBuild) { throw "PetNotch needs Windows 10 version 2004 (build $OldestBuild) or later, and this is build $build." }

function Install-Sdk {
    $script = Join-Path ([IO.Path]::GetTempPath()) "dotnet-install-$PID.ps1"
    try {
        Invoke-WebRequest 'https://dot.net/v1/dotnet-install.ps1' -OutFile $script -UseBasicParsing
        $signature = Get-AuthenticodeSignature $script
        if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') { throw 'The installation script of .NET is not signed by Microsoft. Nothing was installed.' }
        & $script -Version $SdkVersion -InstallDir $UserDotNet -NoPath
    }
    finally { Remove-Item $script -ErrorAction SilentlyContinue }
}

if (-not (Find-DotNet) -and $InstallSdk) { Install-Sdk }
$dotnet = Get-DotNet
Write-Host ".NET SDK    $dotnet"

$inno = Find-InnoSetup
if (-not $inno) { $inno = 'missing. Only scripts\package.ps1 needs it: winget install JRSoftware.InnoSetup' }
Write-Host "Inno Setup  $inno"

Invoke-Tool $dotnet @('restore', "$Root\PetNotch.slnx", '--locked-mode')
Write-Host 'Ready. Try scripts\run.ps1'
