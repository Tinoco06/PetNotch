<#
.SYNOPSIS
    Installs, updates, and uninstalls a package, and checks what each step leaves behind.
.DESCRIPTION
    It does it for real, for the current user, so the installer and the island are seen for a moment. When
    PetNotch is already used on this account it refuses to start, because it could not leave things as they were.
.PARAMETER Setup
    The installer to test. By default, the one made by scripts\package.ps1.
#>
[CmdletBinding()]
param([string]$Setup)

. "$PSScriptRoot\common.ps1"
if (-not $Setup) { $Setup = "$Artifacts\packages\PetNotch-Setup-x64.exe" }
if (-not (Test-Path $Setup)) { throw "$Setup does not exist. Run scripts\package.ps1 first." }

$PatienceSeconds = 120
$silently = '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART'
$folder = "$env:LOCALAPPDATA\Programs\PetNotch"
$data = "$env:LOCALAPPDATA\PetNotch"
$settings = "$data\settings.json"
$shortcut = "$([Environment]::GetFolderPath('Programs'))\PetNotch.lnk"
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$startCommand = "`"$folder\PetNotch.exe`" --background"

# A new account, such as those of GitHub, does not have these keys yet.
function Find-Installation { Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName -like 'PetNotch *' } }
function Get-StartCommand { if (Test-Path $runKey) { (Get-Item $runKey).GetValue('PetNotch') } }

function Assert-That([string]$What, $IsTrue) {
    if (-not $IsTrue) { throw "It should be true, and it is not: $What." }
    Write-Host "  $What"
}

function Invoke-Silently([string]$Program) {
    $process = Start-Process $Program $silently -Wait -PassThru
    if ($process.ExitCode -ne 0) { throw "$(Split-Path $Program -Leaf) failed with exit code $($process.ExitCode)." }
}

$isUsed = (Find-Installation) -or (Test-Path $data) -or (Test-Path $folder) -or (Get-StartCommand) -or (Get-Process PetNotch -ErrorAction SilentlyContinue)
if ($isUsed) { throw 'PetNotch is already used on this account. Nothing was done.' }

try {
    Write-Host 'Installing it, which is only opening it'
    if (-not (Start-Process $Setup -PassThru).WaitForExit(1000 * $PatienceSeconds)) {
        Get-Process 'PetNotch-Setup-*' | Stop-Process
        throw 'The installer is waiting for an answer, and it should not ask anything.'
    }
    Assert-That 'the program is there' (Test-Path "$folder\PetNotch.exe")
    Assert-That 'Windows lists its version' ((Find-Installation).DisplayVersion -eq ((Get-Item "$folder\PetNotch.exe").VersionInfo.ProductVersion -replace '\+.*'))
    Assert-That 'it is in the Start menu' (Test-Path $shortcut)
    Assert-That 'it does not start with Windows until somebody wants it to' ($null -eq (Get-StartCommand))
    $program = Get-Process PetNotch -ErrorAction SilentlyContinue
    Assert-That 'it is open' $program

    Write-Host 'Updating it while it is open'
    $deadline = (Get-Date).AddSeconds($PatienceSeconds)
    while (-not (Test-Path $settings) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 200 }
    $before = (Get-FileHash $settings).Hash
    # What the settings window does.
    Set-ItemProperty $runKey 'PetNotch' $startCommand
    Invoke-Silently $Setup
    Assert-That 'the open copy was closed' $program.HasExited
    Assert-That 'the settings are the same' ((Get-FileHash $settings).Hash -eq $before)
    Assert-That 'it still starts with Windows' ((Get-StartCommand) -eq $startCommand)

    Write-Host 'Uninstalling'
    Invoke-Silently "$folder\unins000.exe"
    Assert-That 'the program is gone' (-not (Test-Path $folder))
    Assert-That 'its shortcut is gone' (-not (Test-Path $shortcut))
    Assert-That 'it does not start with Windows' ($null -eq (Get-StartCommand))
    Assert-That 'Windows does not list it' (-not (Find-Installation))
    Assert-That 'the settings are kept' (Test-Path $settings)
}
finally {
    if (Test-Path "$folder\unins000.exe") { Invoke-Silently "$folder\unins000.exe" }
    if (Test-Path $data) { Remove-Item $data -Recurse -Force }
}
Write-Host 'The installer works.'
