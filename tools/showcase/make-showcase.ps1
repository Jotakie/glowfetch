<#
  Regenerates the screenshots in docs\ (opens and closes windows for about a minute - hands off the mouse).
    powershell -ExecutionPolicy Bypass -File tools\showcase\make-showcase.ps1
#>
$ErrorActionPreference = 'Stop'
$Here = $PSScriptRoot
$Root = Split-Path -Parent (Split-Path -Parent $Here)
$Docs = Join-Path $Root 'docs'
$Raw = Join-Path $env:TEMP 'gf-showcase'
New-Item -ItemType Directory -Force -Path $Docs, $Raw | Out-Null
Add-Type -AssemblyName System.Drawing
$dll = Join-Path $env:TEMP 'gfshot.dll'
if (-not (Test-Path $dll)) { Add-Type -Path (Join-Path $Here 'shot.cs') -ReferencedAssemblies System.Drawing -OutputAssembly $dll -OutputType Library }
Add-Type -Path $dll

$backdrop = Start-Process powershell -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$(Join-Path $Here 'backdrop.ps1')`"" -PassThru
Start-Sleep -Seconds 2

function Shoot([string]$scene, [int]$cols = 104, [int]$rows = 30, [int]$wait = 900) {
    $title = 'glowfetch'     # one window at a time, so the plain title is unique enough
    $flag = Join-Path $Raw "$scene.flag"; Remove-Item $flag -ErrorAction SilentlyContinue
    $argv = @('-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$(Join-Path $Here 'scene.ps1')`"",
        '-Scene', $scene, '-Title', $title, '-Flag', "`"$flag`"", '-Cols', $cols, '-Rows', $rows, '-X', 260, '-Y', 90)
    $p = Start-Process powershell -ArgumentList $argv -PassThru
    $t = 0; while (-not (Test-Path $flag) -and $t -lt 150) { Start-Sleep -Milliseconds 100; $t++ }
    Start-Sleep -Milliseconds $wait
    $out = Join-Path $Raw "$scene.png"
    if (-not [GfShot]::Capture($title, $out)) { Write-Warning "could not find window for $scene" }
    Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 300
    Write-Host "  shot $scene"
    return $out
}

try {
    $hero = Shoot 'hero' 110 32
    $arts = @('skull.blood', 'planet.ocean', 'windows.aurora', 'cat.frost', 'heart.sunset', 'alien.toxic') | ForEach-Object { Shoot "art-$_" 100 24 }
    $glass = @('acrylic.smoke.78', 'clear.violet.55', 'off.smoke.100') | ForEach-Object { Shoot "glass-$_" 100 24 }
    $themes = Shoot 'themes' 72 18
    $tuner = Shoot 'tuner' 100 32 1200
    $rain = Shoot 'rain' 100 26 3500
} finally {
    Stop-Process -Id $backdrop.Id -Force -ErrorAction SilentlyContinue
}

# ---- compose the final images --------------------------------------------------------
function Grid([string[]]$files, [int]$cols, [string]$out, [string[]]$labels = $null, [int]$cellW = 620) {
    $imgs = $files | ForEach-Object { [System.Drawing.Image]::FromFile($_) }
    $gap = 22; $lab = if ($labels) { 40 } else { 0 }
    $cellH = [int]($imgs[0].Height * $cellW / $imgs[0].Width)
    $rows = [Math]::Ceiling($imgs.Count / $cols)
    $W = $cols * $cellW + ($cols + 1) * $gap; $H = $rows * ($cellH + $lab) + ($rows + 1) * $gap
    $bmp = New-Object System.Drawing.Bitmap $W, $H
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $g.Clear([System.Drawing.Color]::FromArgb(255, 13, 11, 23))
    $font = New-Object System.Drawing.Font 'Segoe UI Semibold', 15
    $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 220, 220, 240))
    for ($i = 0; $i -lt $imgs.Count; $i++) {
        $cx = $gap + ($i % $cols) * ($cellW + $gap); $cy = $gap + [Math]::Floor($i / $cols) * ($cellH + $lab + $gap)
        if ($labels) { $g.DrawString($labels[$i], $font, $brush, [single]$cx, [single]$cy + 4) }
        $g.DrawImage($imgs[$i], $cx, $cy + $lab, $cellW, $cellH)
    }
    $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose(); $imgs | ForEach-Object { $_.Dispose() }
    Write-Host "  wrote $out"
}

Copy-Item $hero (Join-Path $Docs 'hero.png') -Force
Grid $arts 2 (Join-Path $Docs 'arts.png') @('skull / blood', 'planet / ocean', 'windows / aurora', 'cat / frost', 'heart / sunset', 'alien / toxic')
Grid $glass 3 (Join-Path $Docs 'glass.png') @('acrylic (frosted + tint)', 'clear (tinted, no frost)', 'off (solid)') 560
Copy-Item $themes (Join-Path $Docs 'themes.png') -Force
Copy-Item $tuner (Join-Path $Docs 'tuner.png') -Force
Copy-Item $rain (Join-Path $Docs 'rain.png') -Force
