<#
.SYNOPSIS
    Measures a published build: how soon it appears, and what it uses at rest, hidden and moving.
.DESCRIPTION
    Runs copies of its own, with temporary settings, for a minute or two. Meanwhile the island opens and
    closes at the top of the main monitor, so it is better not to use the computer. The results depend
    on it and on what else it is doing: repeat before believing a difference. They are also written to
    artifacts\benchmark\results.json.
.PARAMETER Program
    The program to measure. By default, the one made by scripts\publish.ps1.
.PARAMETER Seconds
    How long to look at each situation. Several minutes show whether memory keeps growing.
.PARAMETER SkipFrames
    Leaves out the time between frames, which needs to build the tests.
#>
[CmdletBinding()]
param(
    [string]$Program,
    [ValidateRange(5, 86400)][int]$Seconds = 12,
    [ValidateRange(1, 50)][int]$Starts = 5,
    [switch]$SkipFrames
)

. "$PSScriptRoot\common.ps1"
if (-not $Program) { $Program = "$Artifacts\publish\x64\PetNotch.exe" }
if (-not (Test-Path $Program)) { throw "$Program does not exist. Run scripts\publish.ps1 first." }

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
Add-Type -Namespace PetNotch -Name Windows -MemberDefinition @'
delegate bool Visitor(IntPtr window, IntPtr data);
[DllImport("user32.dll")] static extern bool EnumWindows(Visitor visitor, IntPtr data);
[DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr window);
[DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr window, out int process);

public static bool IsShown(int process)
{
    return !EnumWindows((window, data) =>
    {
        int owner;
        GetWindowThreadProcessId(window, out owner);
        return owner != process || !IsWindowVisible(window);
    }, IntPtr.Zero);
}
'@

$Patience = 15
$Settle = 6
$results = New-Item "$Artifacts\benchmark" -ItemType Directory -Force
$data = "$results\data"

function Start-Copy([bool]$IsIslandEnabled = $true) {
    $null = New-Item $data -ItemType Directory -Force
    @{ general = @{ isIslandEnabled = $IsIslandEnabled; isTrayIconVisible = $false } } | ConvertTo-Json | Set-Content "$data\settings.json" -Encoding ASCII
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $process = Start-Process $Program -ArgumentList '--background', '--data', "`"$data`"" -PassThru
    while ($IsIslandEnabled -and -not [PetNotch.Windows]::IsShown($process.Id)) {
        if ($process.HasExited -or $watch.Elapsed.TotalSeconds -gt $Patience) { throw 'The island did not appear.' }
        Start-Sleep -Milliseconds 5
    }
    $process | Add-Member StartupTime $watch.Elapsed.TotalMilliseconds -PassThru
}

function Stop-Copy($Process) {
    Start-Process $Program -ArgumentList '--quit', '--data', "`"$data`"" -Wait
    if (-not $Process.WaitForExit($Patience * 1000)) { throw 'The application did not close.' }
}

function Read-Memory($Process) { (Get-CimInstance Win32_PerfRawData_PerfProc_Process -Filter "IDProcess = $($Process.Id)").WorkingSetPrivate / 1MB }

# Time that the graphics card has worked for the process, in units of 100 ns. The busiest engine is what matters.
function Read-Graphics($Process) {
    $engines = Get-CimInstance Win32_PerfRawData_GPUPerformanceCounters_GPUEngine -Filter "Name LIKE 'pid_$($Process.Id)_%'" -ErrorAction SilentlyContinue
    [double]($engines | Measure-Object UtilizationPercentage -Maximum).Maximum
}

# Runs something while it measures what the process uses.
function Measure-Usage([string]$Situation, $Process, [scriptblock]$During) {
    Start-Sleep $Settle
    $memory = Read-Memory $Process
    $graphics = Read-Graphics $Process
    $Process.Refresh()
    $processor = $Process.TotalProcessorTime
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt $Seconds) { & $During }
    $Process.Refresh()
    $elapsed = $watch.Elapsed.TotalSeconds
    $memoryNow = Read-Memory $Process
    [pscustomobject]@{
        Situation = $Situation
        CpuPercent = [Math]::Round(100 * ($Process.TotalProcessorTime - $processor).TotalSeconds / $elapsed / [Environment]::ProcessorCount, 3)
        GpuPercent = [Math]::Round(100 * ((Read-Graphics $Process) - $graphics) / 1e7 / $elapsed, 2)
        MemoryMB = [Math]::Round($memoryNow, 1)
        GrowthMB = [Math]::Round($memoryNow - $memory, 1)
        Handles = $Process.HandleCount
    }
}

function Find-Island($Process) {
    $conditions = [Windows.Automation.AndCondition]::new(
        [Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::ProcessIdProperty, $Process.Id),
        [Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::IsExpandCollapsePatternAvailableProperty, $true))
    [Windows.Automation.AutomationElement]::RootElement.FindFirst('Children', $conditions).GetCurrentPattern([Windows.Automation.ExpandCollapsePattern]::Pattern)
}

# The program does not tell when it draws, so a test does it with the same code.
function Measure-Frames {
    $dotnet = Get-DotNet
    $tests = "$results\frames"
    $env:PETNOTCH_FRAME_TIMES = "$results\frames.json"
    Invoke-Tool $dotnet @('build', "$Root\tests\PetNotch.IntegrationTests", '-c', 'Release', '-o', $tests) | Out-Null
    # The published assemblies are compiled in advance, as those that users have.
    Copy-Item "$(Split-Path $Program)\PetNotch*.dll" $tests
    try { Invoke-Tool "$tests\PetNotch.IntegrationTests.exe" @('-explicit', 'only', '-class', 'PetNotch.Tests.FrameTimes') | Out-Null }
    finally { Remove-Item $tests -Recurse -Force }
    Get-Content $env:PETNOTCH_FRAME_TIMES -Raw | ConvertFrom-Json
}

if (Test-Path $data) { Remove-Item $data -Recurse -Force }
$startups = foreach ($i in 1..$Starts) {
    $process = Start-Copy
    $process.StartupTime
    Stop-Copy $process
}

$process = Start-Copy
$usage = @(Measure-Usage 'At rest' $process { Start-Sleep 1 })
$island = Find-Island $process
$usage += Measure-Usage 'Opening and closing' $process {
    $island.Expand()
    Start-Sleep -Milliseconds 700
    $island.Collapse()
    Start-Sleep -Milliseconds 700
}
$usage += Measure-Usage 'At rest again' $process { Start-Sleep 1 }
Stop-Copy $process

$process = Start-Copy -IsIslandEnabled $false
$usage += Measure-Usage 'Hidden' $process { Start-Sleep 1 }
Stop-Copy $process
Remove-Item $data -Recurse -Force

$report = [ordered]@{
    Version = (Get-Item $Program).VersionInfo.ProductVersion
    StartupMs = [ordered]@{ First = [Math]::Round($startups[0]); Median = [Math]::Round(($startups | Sort-Object)[[Math]::Floor($Starts / 2)]) }
    Usage = $usage
}
if (-not $SkipFrames) { $report.FramesMs = Measure-Frames }

$report | ConvertTo-Json -Depth 4 | Set-Content "$results\results.json" -Encoding ASCII
Write-Host "`nPetNotch $($report.Version)"
Write-Host "Startup: $($report.StartupMs.First) ms the first time, $($report.StartupMs.Median) ms usually"
$usage | Format-Table -AutoSize | Out-Host
if (-not $SkipFrames) { Write-Host 'Milliseconds between frames while it moves:'; $report.FramesMs | Format-List | Out-Host }
