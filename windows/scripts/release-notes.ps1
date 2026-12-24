<#
.SYNOPSIS
    Writes the notes of a release in artifacts\release-notes.md, from its section of CHANGELOG.md.
#>
[CmdletBinding()]
param([Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?$')][string]$Version)

. "$PSScriptRoot\common.ps1"
$utf8 = [Text.UTF8Encoding]::new($false)
$changelog = [IO.File]::ReadAllText("$Root\CHANGELOG.md", $utf8)
$section = [regex]::Match($changelog, "(?ms)^## \[$([regex]::Escape($Version))\][^\n]*\n(?<notes>.*?)(?=^## |^\[[^\]]+\]: |\z)")
if (-not $section.Success) { throw "CHANGELOG.md has no section for $Version. Write it before making the tag." }

$downloads = @'
### Which file do I need?

- **PetNotch-Setup-x64.exe** installs it for your user, without administrator rights.
- **PetNotch-Portable-x64.zip** needs no installation: extract it and open PetNotch.exe.
- **SHA256SUMS.txt** has the checksums of both.

Windows may say that it does not know the program, because few people have downloaded it yet. Compare its
checksum with `Get-FileHash`, and then choose *More info* and *Run anyway*.
'@

$null = New-Item $Artifacts -ItemType Directory -Force
$notes = $section.Groups['notes'].Value.Trim() + "`n`n" + $downloads.Replace("`r", '') + "`n"
[IO.File]::WriteAllText("$Artifacts\release-notes.md", $notes, $utf8)
Write-Host "$Artifacts\release-notes.md"
