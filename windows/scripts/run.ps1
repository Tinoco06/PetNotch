<#
.SYNOPSIS
    Builds the application and runs it until it is closed.
.DESCRIPTION
    It keeps its settings in artifacts\data, so it does not disturb a copy that is installed.
.PARAMETER Arguments
    Passed to the application. For example --settings opens the settings window, and --quit closes the copy
    that is running.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [ValidateSet('Debug', 'Release')][string]$Configuration = 'Debug',
    [Parameter(ValueFromRemainingArguments)][string[]]$Arguments = @()
)

. "$PSScriptRoot\common.ps1"
Invoke-Tool (Get-DotNet) (@('run', '--project', "$Root\src\PetNotch.App", '-c', $Configuration, '--', '--data', "$Artifacts\data") + $Arguments)
