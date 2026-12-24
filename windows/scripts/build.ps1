<#
.SYNOPSIS
    Builds everything, tests included. A warning is an error.
#>
[CmdletBinding()]
param([ValidateSet('Debug', 'Release')][string]$Configuration = 'Debug')

. "$PSScriptRoot\common.ps1"
Invoke-Tool (Get-DotNet) @('build', "$Root\PetNotch.slnx", '-c', $Configuration)
