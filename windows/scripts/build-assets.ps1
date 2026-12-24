<#
.SYNOPSIS
    Draws the pets and the application icon from their sources.
.DESCRIPTION
    Each assets\art\<pet>\<clip>.txt has one line per row of pixels, with the frames side by side
    and separated by a space. A dot is transparent; any other character is a color of palette.txt.
    The results are part of the repository, so this is only needed after changing the art.
#>
[CmdletBinding()]
param()

. "$PSScriptRoot\common.ps1"
Add-Type -AssemblyName System.Drawing

function Save-Strip([string]$Source, [hashtable]$Palette, [string]$Target) {
    $rows = @(Get-Content $Source | ForEach-Object { $_.Replace(' ', '') })
    $bitmap = [Drawing.Bitmap]::new($rows[0].Length, $rows.Count)
    try {
        for ($y = 0; $y -lt $rows.Count; $y++) {
            if ($rows[$y].Length -ne $bitmap.Width) { throw "${Source}: row $($y + 1) does not have $($bitmap.Width) pixels." }
            for ($x = 0; $x -lt $bitmap.Width; $x++) {
                $symbol = [string]$rows[$y][$x]
                if ($symbol -eq '.') { continue }
                if (-not $Palette.ContainsKey($symbol)) { throw "${Source}: '$symbol' is not in the palette." }
                $bitmap.SetPixel($x, $y, $Palette[$symbol])
            }
        }
        $bitmap.Save($Target, [Drawing.Imaging.ImageFormat]::Png)
    }
    finally { $bitmap.Dispose() }
}

function New-Color([string]$Hex) { [Drawing.ColorTranslator]::FromHtml($Hex) }

# Nori looking over the tide line.
function New-IconImage([int]$Size) {
    $bitmap = [Drawing.Bitmap]::new($Size, $Size)
    $canvas = [Drawing.Graphics]::FromImage($bitmap)
    $canvas.SmoothingMode = 'AntiAlias'
    $canvas.PixelOffsetMode = 'HighQuality'
    $brush = { param($hex) [Drawing.SolidBrush]::new((New-Color $hex)) }
    $ground = [Math]::Round(0.7 * $Size)
    $corner = 0.46 * $Size
    $edge = $Size - $corner

    $tile = [Drawing.Drawing2D.GraphicsPath]::new()
    foreach ($arc in @(0, 0, 180), @($edge, 0, 270), @($edge, $edge, 0), @(0, $edge, 90)) { $tile.AddArc($arc[0], $arc[1], $corner, $corner, $arc[2], 90) }
    $tile.CloseFigure()
    $canvas.FillPath((& $brush '#1B222B'), $tile)

    $canvas.SetClip([Drawing.RectangleF]::new(0, 0, $Size, $ground))
    $canvas.FillEllipse((& $brush '#8FABC7'), 0.13 * $Size, 0.2 * $Size, 0.74 * $Size, $Size)
    $canvas.FillEllipse((& $brush '#E3EDF5'), 0.33 * $Size, 0.54 * $Size, 0.34 * $Size, 0.4 * $Size)
    # Whole pixels keep the face sharp in the notification area.
    $width = [Math]::Max(1, [Math]::Round(0.075 * $Size))
    $height = [Math]::Max(2, [Math]::Round(0.14 * $Size))
    $inset = [Math]::Round(0.31 * $Size)
    foreach ($x in $inset, ($Size - $inset - $width)) { $canvas.FillRectangle((& $brush '#131A23'), $x, [Math]::Round(0.38 * $Size), $width, $height) }
    $canvas.FillEllipse((& $brush '#131A23'), 0.445 * $Size, 0.545 * $Size, 0.11 * $Size, 0.075 * $Size)

    $canvas.SetClip($tile)
    $canvas.FillRectangle((& $brush '#F4B04F'), 0, $ground, $Size, [Math]::Max(1, [Math]::Round(0.065 * $Size)))
    $canvas.Dispose()
    $bitmap
}

function Save-Icon([string]$Target, [int[]]$Sizes) {
    $images = foreach ($size in $Sizes) {
        $stream = [IO.MemoryStream]::new()
        (New-IconImage $size).Save($stream, [Drawing.Imaging.ImageFormat]::Png)
        , $stream.ToArray()
    }
    $writer = [IO.BinaryWriter]::new([IO.File]::Create($Target))
    try {
        foreach ($value in 0, 1, $Sizes.Count) { $writer.Write([uint16]$value) }
        $offset = 6 + 16 * $Sizes.Count
        for ($i = 0; $i -lt $Sizes.Count; $i++) {
            foreach ($value in ($Sizes[$i] % 256), ($Sizes[$i] % 256), 0, 0) { $writer.Write([byte]$value) }
            foreach ($value in 1, 32) { $writer.Write([uint16]$value) }
            foreach ($value in $images[$i].Length, $offset) { $writer.Write([uint32]$value) }
            $offset += $images[$i].Length
        }
        foreach ($image in $images) { $writer.Write([byte[]]$image) }
    }
    finally { $writer.Dispose() }
}

foreach ($pet in Get-ChildItem "$Root\assets\art" -Directory) {
    $palette = @{}
    foreach ($line in Get-Content "$($pet.FullName)\palette.txt") { $palette[$line.Substring(0, 1)] = New-Color $line.Substring(2) }
    foreach ($source in Get-ChildItem $pet.FullName -Filter *.txt | Where-Object Name -ne 'palette.txt') {
        Save-Strip $source.FullName $palette "$Root\assets\pets\$($pet.Name)\$($source.BaseName).png"
    }
    Write-Host "Drew $($pet.Name)."
}
Save-Icon "$Root\assets\icons\petnotch.ico" 16, 20, 24, 32, 40, 48, 64, 128, 256
(New-IconImage 512).Save("$Root\assets\branding\petnotch.png", [Drawing.Imaging.ImageFormat]::Png)
Write-Host 'Drew the icon.'
