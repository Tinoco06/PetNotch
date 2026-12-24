<#
.SYNOPSIS
    Builds and runs every test.
.PARAMETER Coverage
    Also measures which lines the tests reach, and fails if a project is below the minimum.
.PARAMETER NoBuild
    Uses what is already built.
#>
[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')][string]$Configuration = 'Debug',
    [switch]$Coverage,
    [switch]$NoBuild
)

. "$PSScriptRoot\common.ps1"

$MinimumCoverage = 0.8
# How much of this runs depends on what the computer has connected and playing, so it is measured apart, without a minimum.
$Devices = '\\PetNotch\.Platform\.Windows\\(Audio|Bluetooth|Media)\\'
$results = "$Artifacts\test-results"

# A line counts once, and is covered if any of the test projects reaches it.
function Measure-Coverage {
    $lines = @{}
    foreach ($report in Get-ChildItem $results -Filter *.cobertura.xml) {
        foreach ($class in ([xml](Get-Content $report.FullName -Raw)).SelectNodes('//class')) {
            $file = $class.filename
            if ($file -notmatch '\\src\\(?<project>[^\\]+)\\' -or $file -match '\\obj\\|\.g\.cs$|\.xaml$') { continue }
            $project = $Matches.project
            if ($file -match $Devices) { $project += ' (devices)' }
            if (-not $lines.ContainsKey($project)) { $lines[$project] = @{} }
            foreach ($line in $class.SelectNodes('lines/line')) {
                $key = "${file}:$($line.number)"
                $lines[$project][$key] = $lines[$project][$key] -or [int]$line.hits -gt 0
            }
        }
    }
    foreach ($project in $lines.Keys | Sort-Object) {
        $covered = @($lines[$project].Values | Where-Object { $_ }).Count
        [pscustomobject]@{ Project = $project; Lines = $lines[$project].Count; Covered = $covered / $lines[$project].Count }
    }
}

$arguments = @('test', '--solution', "$Root\PetNotch.slnx", '-c', $Configuration, '--report-trx', '--results-directory', $results)
if ($NoBuild) { $arguments += '--no-build' }
if ($Coverage) { $arguments += '--coverage', '--coverage-output-format', 'cobertura' }
if (Test-Path $results) { Remove-Item $results -Recurse -Force }
Invoke-Tool (Get-DotNet) $arguments

if ($Coverage) {
    $report = @(Measure-Coverage)
    $report | Format-Table Project, Lines, @{ Name = 'Covered'; Expression = { $_.Covered.ToString('P1') }; Align = 'Right' } | Out-Host
    $low = @($report | Where-Object { $_.Covered -lt $MinimumCoverage -and $_.Project -notlike '*(devices)' })
    if ($low) { throw "Below the minimum coverage of $($MinimumCoverage.ToString('P0')): $($low.Project -join ', ')." }
}
