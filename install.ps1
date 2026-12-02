<#
  glowfetch installer (per-user, no admin needed). Safe to run again; it updates in place.

    powershell -ExecutionPolicy Bypass -File install.ps1            everything
    ... install.ps1 -NoCmd                                           skip the CMD hook
    ... install.ps1 -NoPowerShell                                    skip the PowerShell hook
    ... install.ps1 -NoTerminal                                      leave Windows Terminal settings alone

  What it touches (all undone by uninstall.ps1):
    HKCU\Console  VirtualTerminalLevel=1                 colours/escape codes everywhere
    HKCU\Software\Microsoft\Command Processor  AutoRun    runs glowfetch-cmd.bat in interactive CMD
    HKCU\Environment  PROMPT                             neon CMD prompt
    your PowerShell profile(s)                           one marked line that loads glowfetch-profile.ps1
    Windows Terminal settings.json (if installed)        neon glow shader + colour scheme (backup kept)
#>
param([switch]$NoCmd, [switch]$NoPowerShell, [switch]$NoTerminal, [switch]$TerminalOnly, [switch]$Quiet)
if ($TerminalOnly) { $NoCmd = $true; $NoPowerShell = $true }

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$StateDir = Join-Path $env:LOCALAPPDATA 'glowfetch'
$StatePath = Join-Path $StateDir 'install-state.txt'
New-Item -ItemType Directory -Force -Path $StateDir | Out-Null

$E = [char]27
function Say($msg) { if (-not $Quiet) { Write-Host "  $E[38;2;0;229;255m>$E[0m $msg" } }
function Warn($msg) { if (-not $Quiet) { Write-Host "  $E[38;2;255;170;60m!$E[0m $msg" } }

# remember the original values once, so uninstall can put them back
$state = @{}
if (Test-Path $StatePath) { foreach ($l in [IO.File]::ReadAllLines($StatePath)) { $i = $l.IndexOf('='); if ($i -gt 0) { $state[$l.Substring(0, $i)] = $l.Substring($i + 1) } } }
function Remember($key, $value) { if (-not $state.ContainsKey($key)) { $state[$key] = if ($null -eq $value) { '<none>' } else { "$value" } } }

if (-not $Quiet) {
    Write-Host ''
    Write-Host "  $E[1m$E[38;2;255;43;214mg l o w $E[38;2;0;229;255mf e t c h$E[0m  installer"
    Write-Host ''
}

# glass settings from config.json (gf -Glass / -Tint / -Opacity / -GlassTune write them)
$gfGlass = 'acrylic'; $gfOpacity = 80
$cfgFile = Join-Path $Root 'config.json'
if (Test-Path $cfgFile) {
    $cfgRaw = [IO.File]::ReadAllText($cfgFile)
    if ($cfgRaw -match '"glass"\s*:\s*"(\w+)"') { $gfGlass = $Matches[1] }
    if ($cfgRaw -match '"opacity"\s*:\s*(\d+)') { $gfOpacity = [int]$Matches[1] }
}

# ---- 1. escape codes in every console window -----------------------------------------
if (-not $TerminalOnly) {
$con = 'HKCU:\Console'
Remember 'VirtualTerminalLevel' (Get-ItemProperty $con -Name VirtualTerminalLevel -ErrorAction SilentlyContinue).VirtualTerminalLevel
Set-ItemProperty $con -Name VirtualTerminalLevel -Value 1 -Type DWord
Say 'enabled true-colour escape codes for console windows'
}

# ---- 2. PowerShell profile(s) ------------------------------------------------------------
if (-not $NoPowerShell) {
    # Stock Windows blocks all profile scripts (policy 'Restricted'). RemoteSigned is the usual setting
    # for running your own local scripts; only the current user's scope is changed, uninstall restores it.
    $ep = "$(Get-ExecutionPolicy)"
    if ($ep -eq 'Restricted' -or $ep -eq 'AllSigned' -or $ep -eq 'Undefined') {
        Remember 'ExecutionPolicy' "$(Get-ExecutionPolicy -Scope CurrentUser)"
        try {
            Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force -ErrorAction Stop
            Say 'set the PowerShell execution policy (current user) to RemoteSigned so your profile can load'
        } catch { Warn "could not change the execution policy ($($_.Exception.Message)); PowerShell may not load the profile" }
        if ("$(Get-ExecutionPolicy)" -eq 'Restricted') { Warn 'a group policy keeps PowerShell profiles blocked on this PC; the CMD hook still works' }
    }
    $docs = [Environment]::GetFolderPath('MyDocuments')
    $profiles = @(Join-Path $docs 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1')
    if (Get-Command pwsh -ErrorAction SilentlyContinue) { $profiles += Join-Path $docs 'PowerShell\Microsoft.PowerShell_profile.ps1' }
    $hookPath = (Join-Path $Root 'glowfetch-profile.ps1').Replace("'", "''")
    $block = "# >>> glowfetch >>>`r`n. '$hookPath'`r`n# <<< glowfetch <<<"
    foreach ($p in $profiles) {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $p) | Out-Null
        $text = if (Test-Path $p) { [IO.File]::ReadAllText($p) } else { '' }
        $text = [regex]::Replace($text, '(?s)\r?\n?# >>> glowfetch >>>.*?# <<< glowfetch <<<\r?\n?', "`r`n")
        $text = $text.TrimEnd() + "`r`n`r`n" + $block + "`r`n"
        [IO.File]::WriteAllText($p, $text.TrimStart(), (New-Object System.Text.UTF8Encoding $true))
        Say "hooked PowerShell profile  $p"
    }
}

# ---- 3. CMD: AutoRun + neon PROMPT ----------------------------------------------------------
if (-not $NoCmd) {
    $cp = 'HKCU:\Software\Microsoft\Command Processor'
    if (-not (Test-Path $cp)) { New-Item -Path $cp -Force | Out-Null }
    $prev = (Get-ItemProperty $cp -Name AutoRun -ErrorAction SilentlyContinue).AutoRun
    if ($prev -and $prev -match 'glowfetch') { $prev = $state['AutoRun']; if ($prev -eq '<none>') { $prev = $null } }
    Remember 'AutoRun' $prev
    $bat = '"' + (Join-Path $Root 'glowfetch-cmd.bat') + '"'
    $auto = if ($prev) { "$prev & call $bat" } else { $bat }
    Set-ItemProperty $cp -Name AutoRun -Value $auto -Type String
    Say 'hooked CMD (AutoRun, interactive windows only)'

    Remember 'PROMPT' ([Environment]::GetEnvironmentVariable('PROMPT', 'User'))
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root 'glowfetch.ps1') -SyncPrompt
    Say 'set the neon CMD prompt'
}

# ---- 4. Windows Terminal: GPU glow shader + scheme ---------------------------------------
if (-not $NoTerminal) {
    $cands = @(
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json",
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json",
        "$env:LOCALAPPDATA\Microsoft\Windows Terminal\settings.json"
    ) | Where-Object { Test-Path $_ }
    if (-not $cands) {
        Warn 'Windows Terminal not found - the GPU glow shader is waiting in shaders\neon-glow.hlsl.'
        Warn 'Install it (winget install Microsoft.WindowsTerminal), open it once, then run install.ps1 again.'
    }
    foreach ($wt in $cands) {
        try {
            $raw = [IO.File]::ReadAllText($wt)
            $bak = "$wt.glowfetch-backup"
            if (-not (Test-Path $bak)) { [IO.File]::WriteAllText($bak, $raw) }
            # strip // and /* */ comments that ConvertFrom-Json in PS 5.1 cannot read (strings are left alone)
            $clean = [regex]::Replace($raw, '("(?:\\.|[^"\\])*")|//[^\r\n]*|/\*.*?\*/', { param($m) if ($m.Groups[1].Success) { $m.Value } else { '' } }, 'Singleline')
            $clean = [regex]::Replace($clean, ',(\s*[}\]])', '$1')
            $j = $clean | ConvertFrom-Json
            if ($j.profiles -isnot [System.Management.Automation.PSCustomObject]) { throw 'old-style profiles list' }
            if (-not $j.profiles.defaults) { $j.profiles | Add-Member -NotePropertyName defaults -NotePropertyValue ([pscustomobject]@{}) -Force }
            $d = $j.profiles.defaults
            $shader = Join-Path $Root 'shaders\neon-glow.hlsl'
            foreach ($kv in @(
                    @('experimental.pixelShaderPath', $shader),
                    @('colorScheme', 'glowfetch neon'),
                    @('opacity', $(if ($gfGlass -eq 'off') { 100 } else { [Math]::Max(20, [Math]::Min(100, $gfOpacity)) })),
                    @('useAcrylic', ($gfGlass -eq 'acrylic' -or $gfGlass -eq 'blur')),
                    @('cursorShape', 'filledBox'))) {
                $d | Add-Member -NotePropertyName $kv[0] -NotePropertyValue $kv[1] -Force
            }
            $scheme = [pscustomobject][ordered]@{
                name = 'glowfetch neon'; background = '#0B0A14'; foreground = '#E6E6F2'; cursorColor = '#FF2BD6'; selectionBackground = '#3A2A5C'
                black = '#1A1826'; red = '#FF3D71'; green = '#2BFFA8'; yellow = '#FFD36E'; blue = '#4D7CFF'; purple = '#B14DFF'; cyan = '#00E5FF'; white = '#CFCFE0'
                brightBlack = '#4A4766'; brightRed = '#FF6E96'; brightGreen = '#6BFFC4'; brightYellow = '#FFE59E'; brightBlue = '#7FA0FF'; brightPurple = '#D08CFF'; brightCyan = '#7FF2FF'; brightWhite = '#FFFFFF'
            }
            $schemes = @($j.schemes | Where-Object { $_.name -ne 'glowfetch neon' }) + $scheme
            $j | Add-Member -NotePropertyName schemes -NotePropertyValue $schemes -Force
            [IO.File]::WriteAllText($wt, ($j | ConvertTo-Json -Depth 32), (New-Object System.Text.UTF8Encoding $false))
            Say "Windows Terminal: neon glow + liquid glass shader, acrylic and scheme on ($wt)"
        } catch {
            Warn "could not edit $wt ($($_.Exception.Message)). Add this to profiles.defaults yourself:"
            Warn "  `"experimental.pixelShaderPath`": `"$((Join-Path $Root 'shaders\neon-glow.hlsl').Replace('\','\\'))`""
        }
    }
}

[IO.File]::WriteAllLines($StatePath, [string[]]@($state.Keys | ForEach-Object { "$_=$($state[$_])" }))
if ($TerminalOnly) { return }

Write-Host ''
Say 'done. Open a new CMD or PowerShell window to see it.  Type  gf -Help  for the extras.'
Write-Host ''
& (Join-Path $Root 'glowfetch.ps1') -NoAnim
