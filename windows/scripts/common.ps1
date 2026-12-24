# Shared by the other scripts. Dot-source it; it does nothing by itself.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Root = Split-Path $PSScriptRoot
$Artifacts = Join-Path $Root 'artifacts'
$UserDotNet = Join-Path $env:LOCALAPPDATA 'Microsoft\dotnet'

# The SDK version is pinned, so every computer builds the same.
$SdkVersion = (Get-Content "$Root\global.json" -Raw | ConvertFrom-Json).sdk.version

function Invoke-Tool([string]$Path, [string[]]$Arguments) {
    & $Path @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$(Split-Path $Path -Leaf) $($Arguments[0]) failed with exit code $LASTEXITCODE." }
}

# Returns the first dotnet able to build the repository, or nothing.
function Find-DotNet {
    $candidates = @(
        (Get-Command dotnet -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
        "$UserDotNet\dotnet.exe"
    )
    Push-Location $Root
    try {
        foreach ($path in $candidates) {
            if (-not $path -or -not (Test-Path $path)) { continue }
            $null = cmd /c "`"$path`" --version 2>nul"
            if ($LASTEXITCODE -eq 0) { return $path }
        }
    }
    finally { Pop-Location }
}

function Get-DotNet {
    $dotnet = Find-DotNet
    if (-not $dotnet) { throw "The .NET SDK $SdkVersion was not found. Run scripts\setup.ps1 to install it for your user, or get it from https://dot.net." }
    # Test programs look for the runtime here when it is not installed for the whole computer.
    $env:DOTNET_ROOT = Split-Path $dotnet
    $env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'
    $env:DOTNET_NOLOGO = '1'
    $dotnet
}

function Find-InnoSetup {
    @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe") |
        Where-Object { Test-Path $_ } | Select-Object -First 1
}
