<#
.SYNOPSIS
    Draws the pictures of the documentation with the interface of the application itself.
.DESCRIPTION
    What they show is invented. Nothing of this computer appears in them.
#>
[CmdletBinding()]
param()

. "$PSScriptRoot\common.ps1"

$env:PETNOTCH_PICTURES = "$Root\docs\images"
$null = New-Item $env:PETNOTCH_PICTURES -ItemType Directory -Force
Invoke-Tool (Get-DotNet) 'build', "$Root\tests\PetNotch.IntegrationTests"
Invoke-Tool "$Artifacts\bin\PetNotch.IntegrationTests\debug\PetNotch.IntegrationTests.exe" '-explicit', 'only', '-class', 'PetNotch.Tests.Pictures'
