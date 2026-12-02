# Runs inside a fresh console window: sizes it, draws one showcase scene, then waits to be captured.
param([string]$Scene, [string]$Title, [string]$Flag, [int]$Cols = 104, [int]$Rows = 30, [int]$X = 200, [int]$Y = 120)
$ErrorActionPreference = 'SilentlyContinue'
$Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$gf = Join-Path $Root 'glowfetch.ps1'
Add-Type -Path (Join-Path $env:TEMP 'gfshot.dll')
$E = [char]27

# privacy: placeholder name, streamer mode for IPs, home folder shows as ~
$env:USERNAME = 'neo'; $env:COMPUTERNAME = 'glowfetch'
Set-Location $HOME
$Host.UI.RawUI.WindowTitle = $Title
[GfShot]::SetFont('Consolas', 20)
$raw = $Host.UI.RawUI
$raw.BufferSize = New-Object Management.Automation.Host.Size $Cols, 300
$raw.WindowSize = New-Object Management.Automation.Host.Size $Cols, $Rows
$raw.BufferSize = New-Object Management.Automation.Host.Size $Cols, $Rows
[GfShot]::Place($X, $Y)

function Setup([string]$mode = 'acrylic', [string]$tint = 'smoke', [int]$op = 80) {
    # same black background remap glowfetch does on startup, then the glass, then a clean screen
    $bi = [int]$Host.UI.RawUI.BackgroundColor
    $ai = ($bi -band 8) -bor (($bi -band 1) -shl 2) -bor ($bi -band 2) -bor (($bi -band 4) -shr 2)
    if ($bi -ne 0) { [Console]::Write("$E]4;$ai;rgb:00/00/00$E\") }
    & $gf -Glass $mode -Tint $tint -Opacity $op | Out-Null
    [Console]::Write("$E[0m$E[2J$E[3J$E[H")
}
function Show-Prompt([string]$typed) {
    $env:GF_FORCE_INTERACTIVE = '1'
    . (Join-Path $Root 'glowfetch-profile.ps1')
    $global:__gf_splash = $false
    [Console]::Write((prompt) + "$E[38;2;236;236;246m" + $typed + "$E[0m")
}
function Ready { Set-Content -Path $Flag -Value 'ready' }

switch -Wildcard ($Scene) {
    'hero' {
        Setup 'acrylic' 'smoke' 78
        & $gf -NoAnim -Set mask=true -Art sun -Theme synthwave
        Show-Prompt 'gf -Theme vapor'
    }
    'art-*' {
        $a, $t = $Scene.Substring(4).Split('.')
        Setup
        & $gf -NoAnim -Set mask=true tips=false -Art $a -Theme $t
    }
    'glass-*' {
        $mode, $tint, $op = $Scene.Substring(6).Split('.')
        Setup $mode $tint ([int]$op)
        & $gf -NoAnim -Set mask=true tips=false -Art ghost -Theme aurora
    }
    'themes' {
        Setup
        & $gf -Themes -Theme synthwave -Set theme=synthwave
    }
    'tuner' {
        Setup 'acrylic' 'violet' 70
        & $gf -NoAnim -Set mask=true tips=false -Art planet -Theme vapor
        Ready
        & $gf -GlassTune -Theme vapor -Set glass=acrylic tint=violet opacity=70
    }
    'rain' {
        Setup 'acrylic' 'smoke' 85
        Ready
        & $gf -Rain -Theme matrix
    }
}
Ready
Start-Sleep -Seconds 120
