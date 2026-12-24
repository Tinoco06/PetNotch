<#
.SYNOPSIS
    Builds the program with .NET included, ready to run on a computer that has neither.
.PARAMETER Version
    The version of Directory.Build.props when it is not given.
#>
[CmdletBinding()]
param(
    [ValidateSet('x64', 'arm64')][string]$Architecture = 'x64',
    [ValidatePattern('^(\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?)?$')][string]$Version
)

. "$PSScriptRoot\common.ps1"
$dotnet = Get-DotNet
$target = "$Artifacts\publish\$Architecture"
if (Test-Path $target) { Remove-Item $target -Recurse -Force }

$arguments = @('publish', "$Root\src\PetNotch.App", '-c', 'Release', '-r', "win-$Architecture", '--self-contained', '-p:PublishReadyToRun=true', '-o', $target)
if ($Version) { $arguments += "-p:Version=$Version" }
Invoke-Tool $dotnet $arguments

# .NET asks for its license to go with it.
$licenses = New-Item "$target\licenses" -ItemType Directory
Copy-Item "$Root\LICENSE", "$Root\THIRD_PARTY_NOTICES.md" $licenses
Copy-Item "$(Split-Path $dotnet)\LICENSE.txt" "$licenses\DOTNET-LICENSE.txt"
Copy-Item "$(Split-Path $dotnet)\ThirdPartyNotices.txt" "$licenses\DOTNET-THIRD-PARTY-NOTICES.txt"

$size = (Get-ChildItem $target -Recurse -File | Measure-Object Length -Sum).Sum / 1MB
Write-Host "$target ($([Math]::Round($size)) MB)"
