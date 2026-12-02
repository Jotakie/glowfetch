<#
  glowfetch - a neon system-info splash for CMD and PowerShell.

    gf                         show the splash
    gf -Art skull              use an art just this once      (gf -List to see them)
    gf -Theme matrix           use a colour theme just once   (gf -Themes to see them)
    gf -Art cat -Theme frost -Save        make it the default
    gf -Glow 3 -Save           glow strength 0..3
    gf -Set animate=false -Save           any config key
    gf -Gallery                every art in the current theme
    gf -Rain                   themed digital rain (any key quits)
    gf -Help

  This file is ASCII only on purpose (Windows PowerShell 5.1 reads BOM-less scripts as ANSI).
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string]$Art,
    [string]$Theme,
    [int]$Glow = -1,
    [string]$Glass,
    [string]$Tint,
    [int]$Opacity = -1,
    [switch]$GlassTune,
    [string[]]$Set,
    [switch]$Save,
    [switch]$List,
    [switch]$Themes,
    [switch]$Gallery,
    [switch]$Rain,
    [switch]$Refresh,
    [switch]$NoAnim,
    [switch]$Startup,
    [switch]$SyncPrompt,
    [switch]$RefreshIP,
    [switch]$Help,
    [string]$Shell,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest
)

$ErrorActionPreference = 'SilentlyContinue'
$Root      = $PSScriptRoot
$ArtDir    = Join-Path $Root 'arts'
$CfgPath   = Join-Path $Root 'config.json'
$CacheDir  = Join-Path $env:LOCALAPPDATA 'glowfetch'
$RenderVer = 5
New-Item -ItemType Directory -Force -Path $CacheDir | Out-Null

# Never print into pipes / redirected output when started automatically.
if ($Startup -and ([Console]::IsOutputRedirected -or [Console]::IsInputRedirected)) { return }

try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false } catch {}

$ESC = [char]27
$RST = "$ESC[0m"
$FULL = [string][char]0x2588; $UPPER = [string][char]0x2580; $LOWER = [string][char]0x2584
$SHADE = [string][char]0x2591; $HLINE = [string][char]0x2500
$TL = [string][char]0x250C; $BL = [string][char]0x2514; $RAQ = [string][char]0x00BB; $MID = [string][char]0x00B7

# ------------------------------------------------------------------ themes
$ThemeDefs = [ordered]@{
    synthwave = 'ff2bd6', 'b14dff', '00e5ff'
    vapor     = 'ff71ce', 'b967ff', '01cdfe', '05ffa1'
    matrix    = '0b5d1e', '00ff41', 'c8ffc8'
    inferno   = 'ffe25c', 'ff8a00', 'ff2d55', 'b0004e'
    frost     = 'ffffff', '9be7ff', '3fa9ff', '5a5cff'
    aurora    = '00ffa3', '00d4ff', '8a5cff', 'ff4fd8'
    sunset    = 'ffd36e', 'ff7b54', 'e0306b', '7a2aa8'
    toxic     = 'eaff00', '39ff14', '00ffc8'
    blood     = 'ff8080', 'ff1a1a', '8a0000'
    ocean     = '7fe3ff', '1793d1', '2b4fff'
    gold      = 'fff3b0', 'ffcc33', 'd48a00'
    rainbow   = 'ff3b3b', 'ffb03b', 'f6ff3b', '3bff6a', '3be3ff', '5a6bff', 'd23bff'
    mono      = 'ffffff', 'b8bcc8', '6d7385'
}

function ConvertFrom-Hex([string]$h) {
    return ,@([Convert]::ToInt32($h.Substring(0, 2), 16), [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16))
}
function Get-Stops([string]$name) {
    $list = New-Object System.Collections.ArrayList
    foreach ($h in $ThemeDefs[$name]) { [void]$list.Add((ConvertFrom-Hex $h)) }
    return ,$list.ToArray()
}
function Get-Grad($stops, [double]$t) {
    if ($t -lt 0) { $t = 0 } elseif ($t -gt 1) { $t = 1 }
    $n = $stops.Count - 1
    $p = $t * $n; $i = [int][Math]::Floor($p); if ($i -ge $n) { $i = $n - 1 }
    $f = $p - $i; $a = $stops[$i]; $b = $stops[$i + 1]
    return ,@([int]($a[0] + ($b[0] - $a[0]) * $f), [int]($a[1] + ($b[1] - $a[1]) * $f), [int]($a[2] + ($b[2] - $a[2]) * $f))
}
function Fg($c) { return "$ESC[38;2;$($c[0]);$($c[1]);$($c[2])m" }
function Bg($c) { return "$ESC[48;2;$($c[0]);$($c[1]);$($c[2])m" }
function Mix($a, $b, [double]$t) {
    return ,@([int]($a[0] + ($b[0] - $a[0]) * $t), [int]($a[1] + ($b[1] - $a[1]) * $t), [int]($a[2] + ($b[2] - $a[2]) * $t))
}
function Grad-Text([string]$s, $stops, [double]$t0 = 0, [double]$t1 = 1) {
    $sb = New-Object System.Text.StringBuilder
    $n = [Math]::Max(1, $s.Length - 1)
    for ($i = 0; $i -lt $s.Length; $i++) {
        [void]$sb.Append((Fg (Get-Grad $stops ($t0 + ($t1 - $t0) * $i / $n)))).Append($s[$i])
    }
    return $sb.ToString()
}

$WHITE = @(236, 236, 246); $DIM = @(98, 100, 122); $DARK = @(52, 54, 70)

# ------------------------------------------------------------------ config
$Defaults = [ordered]@{ art = 'random'; theme = 'synthwave'; glow = 2; animate = $true; clear = $true; tips = $true; prompt = $true; glass = 'acrylic'; tint = 'smoke'; opacity = 80; publicip = $true; mask = $false
    sheen = '0.10'; rim = '0.16'; refract = '1.5'; bloom = '0.55'; halo = '0.85'; scanlines = '0.07'; vignette = '0.10'
}
function Read-Config {
    $cfg = [ordered]@{}
    foreach ($k in $Defaults.Keys) { $cfg[$k] = $Defaults[$k] }
    if (Test-Path $CfgPath) {
        try {
            $raw = [IO.File]::ReadAllText($CfgPath)
            foreach ($m in [regex]::Matches($raw, '"(\w+)"\s*:\s*("((?:[^"\\]|\\.)*)"|true|false|-?\d+)')) {
                $cfg[$m.Groups[1].Value] = if ($m.Groups[3].Success) { $m.Groups[3].Value } else { ConvertTo-Typed $m.Groups[2].Value }
            }
        } catch {}
    }
    return $cfg
}
function ConvertTo-Typed([string]$v) {
    if ($v -match '^(true|on|yes)$') { return $true }
    if ($v -match '^(false|off|no)$') { return $false }
    if ($v -match '^-?\d+$') { return [int]$v }
    return $v
}
$Cfg = Read-Config
# -Set accepts 'a=1 b=2', 'a=1,b=2' or several values; stray key=value words count too
$Set = @(@($Set) + @($Rest) | Where-Object { $_ } | ForEach-Object { $_ -split '[,\s]+' } | Where-Object { $_ -match '=' })
if ($Set) { foreach ($kv in $Set) { $i = $kv.IndexOf('='); if ($i -gt 0) { $Cfg[$kv.Substring(0, $i).Trim()] = ConvertTo-Typed $kv.Substring($i + 1).Trim() } } }
if ($Art)   { $Cfg.art = $Art.ToLower() }
if ($Theme) { $Cfg.theme = $Theme.ToLower() }
if ($Glow -ge 0) { $Cfg.glow = [Math]::Min(3, $Glow) }
if ($Glass) { $Cfg.glass = $Glass.ToLower() }
if ($Tint) { $Cfg.tint = $Tint.ToLower().TrimStart('#') }
if ($Opacity -ge 0) { $Cfg.opacity = [Math]::Max(20, [Math]::Min(100, $Opacity)) }
$GlassChanged = [bool]($Glass -or $Tint -or $Opacity -ge 0 -or (@($Set) -match '^(glass|tint|opacity)='))
if (@('acrylic', 'blur', 'clear', 'off', 'true', 'false') -notcontains "$($Cfg.glass)".ToLower()) {
    Write-Host "Unknown glass mode '$($Cfg.glass)'. Try: acrylic, blur, clear, off" -ForegroundColor Red; return
}

$ArtNames = @(Get-ChildItem $ArtDir -Filter *.txt | ForEach-Object { $_.BaseName } | Sort-Object)

if ($Cfg.theme -ne 'random' -and -not $ThemeDefs.Contains($Cfg.theme)) {
    Write-Host "Unknown theme '$($Cfg.theme)'. Try: $($ThemeDefs.Keys -join ', '), random" -ForegroundColor Red; return
}
if ($Cfg.art -ne 'random' -and $ArtNames -notcontains $Cfg.art) {
    Write-Host "Unknown art '$($Cfg.art)'. Try: $($ArtNames -join ', '), random" -ForegroundColor Red; return
}

$ThemeName = $Cfg.theme
if ($ThemeName -eq 'random') { $ThemeName = @($ThemeDefs.Keys) | Get-Random }
$ArtName = $Cfg.art
if ($ArtName -eq 'random') { $ArtName = $ArtNames | Get-Random }
$Stops = Get-Stops $ThemeName
$global:GF_Stops = $Stops          # the PowerShell prompt picks the same theme up
$global:GF_ThemeName = $ThemeName

# ------------------------------------------------------------------ cmd prompt (PROMPT env var)
function Get-CmdPrompt($stops) {
    $c0 = Get-Grad $stops 0; $c1 = Get-Grad $stops 0.5; $c2 = Get-Grad $stops 1
    function P($c) { return '$E[38;2;' + $c[0] + ';' + $c[1] + ';' + $c[2] + 'm' }
    $ink = Mix $WHITE $c2 0.25
    $u = $env:USERNAME.ToLower(); $h = $env:COMPUTERNAME.ToLower()
    return (P $c0) + $TL + $HLINE + (P $c1) + '[ ' + '$E[1m' + (P $c0) + $u + '$E[22m' + (P $DIM) + '@' + (P $c2) + $h + (P $c1) + ' ]' +
        (P $c1) + $HLINE + '[ ' + (P $WHITE) + '$P' + (P $c1) + ' ]' +
        '$E[999C$E[12D' + (P $DIM) + '$T' + '$_' +
        (P $c0) + $BL + $HLINE + (P $c2) + $RAQ + ' ' + (P $ink)
}
function Sync-CmdPrompt($stops) {
    [Environment]::SetEnvironmentVariable('PROMPT', (Get-CmdPrompt $stops), 'User')
}
function Test-CmdHook {
    $v = (Get-ItemProperty 'HKCU:\Software\Microsoft\Command Processor' -Name AutoRun -ErrorAction SilentlyContinue).AutoRun
    return ($v -and $v -match 'glowfetch')
}

if ($SyncPrompt) {
    $s = if ($Cfg.theme -eq 'random') { Get-Stops 'synthwave' } else { $Stops }
    Sync-CmdPrompt $s; return
}

function Save-Config {
    $o = [ordered]@{}; foreach ($k in $Cfg.Keys) { $o[$k] = $Cfg[$k] }
    $o.glass = Resolve-GlassMode $o.glass
    ($o | ConvertTo-Json) | Set-Content -Path $CfgPath -Encoding ASCII
    if (Test-CmdHook) { $s = if ($Cfg.theme -eq 'random') { Get-Stops 'synthwave' } else { $Stops }; Sync-CmdPrompt $s }
    Sync-Shader
    if (Test-WindowsTerminal) {   # push glass mode / opacity into Windows Terminal too
        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root 'install.ps1') -TerminalOnly -Quiet | Out-Null
    }
}

# ------------------------------------------------------------------ art loading & rendering
function Read-ArtLines([string]$path) {
    $raw = [IO.File]::ReadAllLines($path, [Text.Encoding]::UTF8)
    $lines = New-Object System.Collections.Generic.List[string]
    if ($raw.Count -gt 0 -and $raw[0].Trim() -eq '#px') {
        $rows = @($raw | Select-Object -Skip 1 | Where-Object { $_.Trim() -ne '' })
        $w = ($rows | Measure-Object -Property Length -Maximum).Maximum
        for ($y = 0; $y -lt $rows.Count; $y += 2) {
            $top = $rows[$y].PadRight($w, '.')
            $bot = if ($y + 1 -lt $rows.Count) { $rows[$y + 1].PadRight($w, '.') } else { ''.PadRight($w, '.') }
            $sb = New-Object System.Text.StringBuilder
            for ($x = 0; $x -lt $w; $x++) {
                $a = $top[$x] -eq '#'; $b = $bot[$x] -eq '#'
                if ($a -and $b) { [void]$sb.Append($FULL) } elseif ($a) { [void]$sb.Append($UPPER) } elseif ($b) { [void]$sb.Append($LOWER) } else { [void]$sb.Append(' ') }
            }
            $lines.Add($sb.ToString().TrimEnd())
        }
    } else {
        foreach ($l in $raw) { $lines.Add($l.TrimEnd()) }
        while ($lines.Count -and $lines[0] -eq '') { $lines.RemoveAt(0) }
        while ($lines.Count -and $lines[$lines.Count - 1] -eq '') { $lines.RemoveAt($lines.Count - 1) }
        $ind = 999
        foreach ($l in $lines) { if ($l.Trim()) { $ind = [Math]::Min($ind, $l.Length - $l.TrimStart().Length) } }
        if ($ind -gt 0 -and $ind -lt 999) { for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Length -ge $ind) { $lines[$i] = $lines[$i].Substring($ind) } } }
    }
    return ,$lines.ToArray()
}

# Glow = a soft halo painted with background colours around every glyph (works in plain conhost).
$GlowParams = @{
    0 = @{ A = 0.0;  S = 1.0; RX = 0; RY = 0 }
    1 = @{ A = 0.13; S = 1.2; RX = 2; RY = 1 }
    2 = @{ A = 0.21; S = 1.7; RX = 3; RY = 1 }
    3 = @{ A = 0.30; S = 2.3; RX = 4; RY = 2 }
}

function Render-Canvas([string[]]$lines, $colorAt, [int]$glow, [int]$padX, [int]$padY, [double]$soft = 1.0) {
    # $colorAt: scriptblock (x, y, w, h) -> rgb for a glyph cell
    $iw = 0; foreach ($l in $lines) { if ($l.Length -gt $iw) { $iw = $l.Length } }
    $W = $iw + 2 * $padX; $H = $lines.Count + 2 * $padY
    $ch = New-Object 'char[,]' $W, $H
    $col = New-Object 'object[,]' $W, $H
    for ($y = 0; $y -lt $H; $y++) { for ($x = 0; $x -lt $W; $x++) { $ch[$x, $y] = ' ' } }
    for ($y = 0; $y -lt $lines.Count; $y++) {
        $l = $lines[$y]
        for ($x = 0; $x -lt $l.Length; $x++) {
            if ($l[$x] -ne ' ') {
                $cx = $x + $padX; $cy = $y + $padY
                $ch[$cx, $cy] = $l[$x]
                $col[$cx, $cy] = & $colorAt $x $y $iw $lines.Count
            }
        }
    }
    $g0 = $GlowParams[[int]$glow]
    $gp = @{ A = $g0.A * $soft; S = $g0.S; RX = $g0.RX; RY = $g0.RY }
    $halo = New-Object 'object[,]' $W, $H
    if ($gp.A -gt 0) {
        $offs = New-Object System.Collections.ArrayList
        for ($dy = - $gp.RY; $dy -le $gp.RY; $dy++) {
            for ($dx = - $gp.RX; $dx -le $gp.RX; $dx++) {
                $d2 = $dx * $dx + 4 * $dy * $dy
                $wgt = $gp.A * [Math]::Exp(- $d2 / (2 * $gp.S * $gp.S))
                if ($wgt -gt 0.02) { [void]$offs.Add(@($dx, $dy, $wgt)) }
            }
        }
        for ($y = 0; $y -lt $H; $y++) {
            for ($x = 0; $x -lt $W; $x++) {
                $r = 0.0; $g = 0.0; $b = 0.0
                foreach ($o in $offs) {
                    $nx = $x + $o[0]; $ny = $y + $o[1]
                    if ($nx -ge 0 -and $ny -ge 0 -and $nx -lt $W -and $ny -lt $H) {
                        $c = $col[$nx, $ny]
                        if ($null -ne $c) {
                            $wt = $o[2]
                            if ($c[0] * $wt -gt $r) { $r = $c[0] * $wt }
                            if ($c[1] * $wt -gt $g) { $g = $c[1] * $wt }
                            if ($c[2] * $wt -gt $b) { $b = $c[2] * $wt }
                        }
                    }
                }
                if (($r + $g + $b) -ge 6) { $halo[$x, $y] = @([int]$r, [int]$g, [int]$b) }
            }
        }
    }
    $out = New-Object System.Collections.Generic.List[string]
    for ($y = 0; $y -lt $H; $y++) {
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.Append($RST)
        $lastF = ''; $lastB = ''
        for ($x = 0; $x -lt $W; $x++) {
            $hb = $halo[$x, $y]
            $bcode = if ($null -ne $hb) { Bg $hb } else { "$ESC[49m" }
            if ($bcode -ne $lastB) { [void]$sb.Append($bcode); $lastB = $bcode }
            $c = $col[$x, $y]
            if ($null -ne $c) {
                $fcode = Fg $c
                if ($fcode -ne $lastF) { [void]$sb.Append($fcode); $lastF = $fcode }
            }
            $glyph = $ch[$x, $y]
            [void]$sb.Append($glyph)
        }
        [void]$sb.Append($RST)
        $out.Add($sb.ToString())
    }
    return @{ Lines = $out.ToArray(); Width = $W; Height = $H }
}

function Get-ArtRender([string]$name, $stops, [string]$themeKey, [int]$glow) {
    $file = Join-Path $ArtDir "$name.txt"
    $stamp = (Get-Item $file).LastWriteTimeUtc.Ticks
    $cache = Join-Path $CacheDir ("art-v{0}-{1}-{2}-g{3}.txt" -f $RenderVer, $name, $themeKey, $glow)
    if ((Test-Path $cache)) {
        $c = [IO.File]::ReadAllLines($cache, [Text.Encoding]::UTF8)
        if ($c.Count -gt 2 -and $c[0] -eq "$stamp") {
            return @{ Width = [int]$c[1]; Lines = @($c | Select-Object -Skip 2); Height = $c.Count - 2 }
        }
    }
    $lines = Read-ArtLines $file
    $isPx = ([IO.File]::ReadAllLines($file) | Select-Object -First 1).Trim() -eq '#px'
    $soft = if ($isPx) { 1.0 } else { 0.6 }
    $st = $stops
    $r = Render-Canvas $lines { param($x, $y, $w, $h) Get-Grad $st ((($x / [Math]::Max(1, $w)) * 0.55) + (($y / [Math]::Max(1, $h)) * 0.45)) } $glow 3 1 $soft
    $save = @("$stamp", "$($r.Width)") + $r.Lines
    [IO.File]::WriteAllLines($cache, $save, (New-Object System.Text.UTF8Encoding $false))
    return $r
}

# ------------------------------------------------------------------ system info
function Get-StaticInfo([switch]$Force) {
    $file = Join-Path $CacheDir 'static.txt'
    if (-not $Force -and (Test-Path $file) -and (((Get-Date) - (Get-Item $file).LastWriteTime).TotalHours -lt 24)) {
        $o = @{}
        foreach ($l in [IO.File]::ReadAllLines($file)) { $i = $l.IndexOf('='); if ($i -gt 0) { $o[$l.Substring(0, $i)] = $l.Substring($i + 1) } }
        if ($o.os) { $o.battery = ($o.battery -eq 'True'); return [pscustomobject]$o }
    }
    $nt = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $build = [int]$nt.CurrentBuild
    $prod = "$($nt.ProductName)"; if ($build -ge 22000) { $prod = $prod -replace 'Windows 10', 'Windows 11' }
    $rel = if ($nt.DisplayVersion) { $nt.DisplayVersion } else { $nt.ReleaseId }
    $arch = if ([Environment]::Is64BitOperatingSystem) { 'x64' } else { 'x86' }
    $cpu = "$((Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0').ProcessorNameString)"
    $cpu = ($cpu -replace '\((R|TM|tm|r)\)', '' -replace ' CPU', '' -replace '\s+', ' ').Trim()
    $bios = Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\BIOS'
    $hostName = "$($bios.SystemManufacturer) $($bios.SystemProductName)".Trim()
    if ($hostName -match 'O\.E\.M|System Product|Default string' -or -not $hostName) { $hostName = "$($bios.BaseBoardManufacturer) $($bios.BaseBoardProduct)".Trim() }
    $hostName = $hostName -replace ' Technology Co\., Ltd\.', '' -replace ' Corporation', '' -replace ' Inc\.', '' -replace 'ASUSTeK COMPUTER INC\.', 'ASUS'
    $gpus = @(); $res = @()
    foreach ($v in @(Get-CimInstance Win32_VideoController)) {
        if ($v.Name -match 'Basic Display|Remote|Virtual|Parsec|Meta') { continue }
        $gpus += ($v.Name -replace '\((R|TM)\)', '').Trim()
        if ($v.CurrentHorizontalResolution) { $res += "$($v.CurrentHorizontalResolution)x$($v.CurrentVerticalResolution) @ $($v.CurrentRefreshRate)Hz" }
    }
    $bat = $false; if (@(Get-CimInstance Win32_Battery).Count -gt 0) { $bat = $true }
    $info = [ordered]@{
        os = "$prod $rel $arch"; kernel = "NT $($nt.CurrentMajorVersionNumber).$($nt.CurrentMinorVersionNumber).$build.$($nt.UBR)"
        build = $build; cpu = "$cpu ($([Environment]::ProcessorCount))"; host = $hostName
        gpu = ($gpus -join ' + '); res = ($res -join ', '); battery = $bat
    }
    try { [IO.File]::WriteAllLines($file, [string[]]@($info.Keys | ForEach-Object { "$_=$($info[$_])" })) } catch {}
    return [pscustomobject]$info
}

function Format-Bytes([double]$b) {
    if ($b -ge 1TB) { return ('{0:0.0} TiB' -f ($b / 1TB)) }
    if ($b -ge 1GB) { return ('{0:0.0} GiB' -f ($b / 1GB)) }
    return ('{0:0} MiB' -f ($b / 1MB))
}
function Format-Uptime {
    $t = [double][Environment]::TickCount; if ($t -lt 0) { $t += 4294967296 }
    $s = [TimeSpan]::FromMilliseconds($t)
    $parts = @()
    if ($s.Days) { $parts += "$($s.Days)d" }
    if ($s.Hours) { $parts += "$($s.Hours)h" }
    $parts += "$($s.Minutes)m"
    return ($parts -join ' ')
}
function Get-LocalIP {
    # Ask the routing table which local address would be used for the default route.
    # A UDP "connect" sends nothing on the wire; 192.0.2.1 is a reserved documentation address.
    try {
        $s = New-Object Net.Sockets.Socket ([Net.Sockets.AddressFamily]::InterNetwork), ([Net.Sockets.SocketType]::Dgram), ([Net.Sockets.ProtocolType]::Udp)
        $s.Connect('192.0.2.1', 9)
        $ip = $s.LocalEndPoint.Address.ToString(); $s.Close()
        if ($ip -and $ip -ne '0.0.0.0') { return $ip }
    } catch {}
    foreach ($ni in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        if ($ni.OperationalStatus -ne 'Up' -or $ni.NetworkInterfaceType -eq 'Loopback') { continue }
        $p = $ni.GetIPProperties()
        if ($p.GatewayAddresses.Count -eq 0) { continue }
        foreach ($u in $p.UnicastAddresses) { if ($u.Address.AddressFamily -eq 'InterNetwork') { return $u.Address.ToString() } }
    }
    return 'offline'
}
function Get-Router([string]$localIp) {
    # Finding the gateway means walking every adapter (~300 ms), so remember it per local IP for an hour.
    $file = Join-Path $CacheDir 'net.txt'
    if ((Test-Path $file) -and (((Get-Date) - (Get-Item $file).LastWriteTime).TotalMinutes -lt 60)) {
        $c = [IO.File]::ReadAllText($file).Trim().Split('=')
        if ($c.Count -eq 2 -and $c[0] -eq $localIp) { return $c[1] }
    }
    $gw = ''
    foreach ($ni in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        if ($ni.OperationalStatus -ne 'Up') { continue }
        $p = $ni.GetIPProperties()
        $mine = $false
        foreach ($u in $p.UnicastAddresses) { if ($u.Address.ToString() -eq $localIp) { $mine = $true } }
        if (-not $mine) { continue }
        foreach ($g in $p.GatewayAddresses) { if ($g.Address.AddressFamily -eq 'InterNetwork' -and $g.Address.ToString() -ne '0.0.0.0') { $gw = $g.Address.ToString(); break } }
        if ($gw) { break }
    }
    if (-not $gw) { $gw = 'none' }
    try { [IO.File]::WriteAllText($file, "$localIp=$gw") } catch {}
    return $gw
}
function Update-PublicIP {
    # api.myip.com first (it often blocks scripts), then ipinfo.io (ip + city + country), then api.ipify.org
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
    $out = $null
    foreach ($u in @('https://api.myip.com', 'https://ipinfo.io/json', 'https://api.ipify.org')) {
        try {
            $rq = [Net.WebRequest]::Create($u); $rq.Timeout = 2500; $rq.UserAgent = 'glowfetch'
            $rs = $rq.GetResponse(); $txt = (New-Object IO.StreamReader $rs.GetResponseStream()).ReadToEnd(); $rs.Close()
            if ($txt -match '"ip"\s*:\s*"([^"]+)"') {
                $out = $Matches[1]
                $where = @()
                if ($txt -match '"city"\s*:\s*"([^"]+)"') { $where += $Matches[1] }
                if ($txt -match '"country"\s*:\s*"([^"]+)"') { $where += $Matches[1] }
                if ($where) { $out += " ($($where -join ', '))" }
            } elseif ($txt.Trim() -match '^[0-9a-fA-F\.:]+$') { $out = $txt.Trim() }
            if ($out) { break }
        } catch {}
    }
    if ($out) { [IO.File]::WriteAllText((Join-Path $CacheDir 'publicip.txt'), $out) }
    return $out
}
function Get-PublicIP {
    # Never wait on the network at startup: show the cached value and refresh it in the background.
    $file = Join-Path $CacheDir 'publicip.txt'
    if (Test-Path $file) {
        $age = ((Get-Date) - (Get-Item $file).LastWriteTime).TotalMinutes
        if ($age -gt 20) {
            try {
                Start-Process -FilePath powershell -WindowStyle Hidden -ArgumentList @('-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-RefreshIP')
                (Get-Item $file).LastWriteTime = Get-Date          # don't spawn again for every window
            } catch {}
        }
        return [IO.File]::ReadAllText($file).Trim()
    }
    return (Update-PublicIP)                                         # first run ever: fetch once (<= ~2.5 s)
}
function Get-ShellName {
    if ($Shell -eq 'cmd') {
        $nt = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        return "cmd.exe $($nt.CurrentMajorVersionNumber).$($nt.CurrentMinorVersionNumber).$($nt.CurrentBuild)"
    }
    if ($Shell) { return $Shell }
    $v = $PSVersionTable.PSVersion
    $ed = if ($PSVersionTable.PSEdition -eq 'Core') { 'PowerShell' } else { 'Windows PowerShell' }
    return "$ed $($v.Major).$($v.Minor)"
}
function Get-TerminalName {
    if ($env:WT_SESSION) { return 'Windows Terminal' }
    if ($env:TERM_PROGRAM -eq 'vscode') { return 'VS Code' }
    if ($env:ConEmuPID) { return 'ConEmu' }
    if ($env:ALACRITTY_LOG) { return 'Alacritty' }
    if ($env:WEZTERM_PANE) { return 'WezTerm' }
    return 'conhost'
}

# ------------------------------------------------------------------ info block
function New-Bar([double]$frac, [int]$width, $stops) {
    if ($frac -lt 0) { $frac = 0 } elseif ($frac -gt 1) { $frac = 1 }
    $n = [int][Math]::Round($frac * $width)
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $width; $i++) {
        if ($i -lt $n) { [void]$sb.Append((Fg (Get-Grad $stops ($i / [Math]::Max(1, $width - 1))))).Append($FULL) }
        else { [void]$sb.Append((Fg $DARK)).Append($SHADE) }
    }
    $pc = Get-Grad $stops $frac
    [void]$sb.Append(' ').Append((Fg $pc)).Append(('{0,3:0}%' -f ($frac * 100)))
    return $sb.ToString()
}

$Tips = @(
    'gf -Rain  for a themed digital rain (any key quits)',
    'gf -Gallery  shows every art in the current theme',
    'gf -Themes  previews all colour themes',
    'gf -Art skull -Theme blood -Save  sets new defaults',
    'gf -Glow 3 -Save  cranks the neon halo to max',
    'drop any .txt into the arts folder and it shows up in gf -List',
    'pixel arts: start a .txt with #px and draw with # and .',
    'gf -Set animate=false -Save  for an instant splash',
    'gf -Set art=random -Save  rolls a new art every window',
    'gf -Set theme=random -Save  rolls a new theme every window',
    'install Windows Terminal to light up the GPU bloom shader'
)

function Build-Info($stops, [int]$maxVal) {
    $st = Get-StaticInfo -Force:$Refresh
    Add-Type -AssemblyName Microsoft.VisualBasic
    $ci = New-Object Microsoft.VisualBasic.Devices.ComputerInfo
    $memT = [double]$ci.TotalPhysicalMemory; $memU = $memT - [double]$ci.AvailablePhysicalMemory

    $rows = New-Object System.Collections.ArrayList   # each: @(label, value, barFrac or $null)
    [void]$rows.Add(@('OS', $st.os, $null))
    [void]$rows.Add(@('Host', $st.host, $null))
    [void]$rows.Add(@('Kernel', $st.kernel, $null))
    [void]$rows.Add(@('Uptime', (Format-Uptime), $null))
    [void]$rows.Add(@('Shell', (Get-ShellName), $null))
    [void]$rows.Add(@('Terminal', (Get-TerminalName), $null))
    if ($st.res) { [void]$rows.Add(@('Display', $st.res, $null)) }
    [void]$rows.Add(@('CPU', $st.cpu, $null))
    if ($st.gpu) { [void]$rows.Add(@('GPU', $st.gpu, $null)) }
    [void]$rows.Add(@('Memory', ('{0} / {1}' -f (Format-Bytes $memU), (Format-Bytes $memT)), ($memU / $memT)))
    $drives = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady -and $_.TotalSize -gt 2GB } | Select-Object -First 3)
    foreach ($d in $drives) {
        $used = [double]$d.TotalSize - [double]$d.TotalFreeSpace
        [void]$rows.Add(@("Disk $($d.Name.TrimEnd('\'))", ('{0} / {1}' -f (Format-Bytes $used), (Format-Bytes $d.TotalSize)), ($used / [double]$d.TotalSize)))
    }
    if ($st.battery) {
        $b = Get-CimInstance Win32_Battery | Select-Object -First 1
        $state = if ($b.BatteryStatus -eq 2) { 'charging' } else { 'on battery' }
        [void]$rows.Add(@('Battery', "$state", ($b.EstimatedChargeRemaining / 100.0)))
    }
    $lip = Get-LocalIP
    $lipShown = if ($Cfg.mask) { $lip -replace '^(\d+\.\d+)\.\d+\.\d+', '$1.x.x' } else { $lip }   # streamer mode
    [void]$rows.Add(@('Local IP', $lipShown, $null))
    if ($Cfg.publicip -and $lip -ne 'offline') {
        $pub = if ($Cfg.mask) { 'hidden (streamer mode)' } else { Get-PublicIP }
        if ($pub) { [void]$rows.Add(@('Public IP', $pub, $null)) }
    }

    $labelW = 10
    $out = New-Object System.Collections.Generic.List[string]
    $user = $env:USERNAME.ToLower(); $hn = $env:COMPUTERNAME.ToLower()
    $title = (Grad-Text $user $stops 0 0.45) + (Fg $DIM) + '@' + (Grad-Text $hn $stops 0.55 1)
    $out.Add("$ESC[1m" + $title + $RST)
    $out.Add((Grad-Text ($HLINE * ($user.Length + $hn.Length + 1)) $stops) + $RST)

    $n = $rows.Count
    for ($i = 0; $i -lt $n; $i++) {
        $r = $rows[$i]
        $lc = Get-Grad $stops ($i / [Math]::Max(1, $n - 1))
        $val = [string]$r[1]
        $hasBar = $null -ne $r[2]
        $room = $maxVal
        if ($hasBar -and $maxVal -ge 42) { $val = $val.PadRight(22) ; $room = $maxVal - 21 }
        elseif ($hasBar) { $hasBar = $false }
        if ($val.Length -gt $room) { $val = $val.Substring(0, [Math]::Max(1, $room - 1)) + '~' }
        $line = "$ESC[1m" + (Fg $lc) + $r[0].PadRight($labelW) + "$ESC[22m" + (Fg $WHITE) + $val
        if ($hasBar) { $line += (New-Bar $r[2] 14 $stops) }
        $out.Add($line + $RST)
    }
    $out.Add('')
    # classic 16-colour palette, then a gradient strip in the theme
    $p1 = ''; $p2 = ''
    for ($i = 0; $i -lt 8; $i++) { $p1 += "$ESC[$(30 + $i)m$FULL$FULL$FULL"; $p2 += "$ESC[$(90 + $i)m$FULL$FULL$FULL" }
    $out.Add($p1 + $RST); $out.Add($p2 + $RST)
    $strip = ''
    for ($i = 0; $i -lt 24; $i++) { $strip += (Fg (Get-Grad $stops ($i / 23))) + $UPPER }
    $out.Add($strip + $RST)
    return ,$out.ToArray()
}

# ------------------------------------------------------------------ digital rain
function Start-Rain($stops) {
    $w = [Console]::WindowWidth - 1; $h = [Console]::WindowHeight - 1
    $glyphs = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ$+-*/=%<>#&@?!:;'.ToCharArray()
    $rnd = New-Object System.Random
    $head = New-Object 'double[]' $w; $spd = New-Object 'double[]' $w; $len = New-Object 'int[]' $w
    for ($x = 0; $x -lt $w; $x++) { $head[$x] = - $rnd.Next(0, $h * 2); $spd[$x] = 0.35 + $rnd.NextDouble() * 0.9; $len[$x] = $rnd.Next(6, [Math]::Max(8, $h)) }
    $hot = Mix $WHITE (Get-Grad $stops 1) 0.3
    $c1 = Fg (Get-Grad $stops 1); $c2 = Fg (Get-Grad $stops 0.5); $c3 = Fg (Mix (Get-Grad $stops 0) @(0, 0, 0) 0.55); $ch = Fg $hot
    [Console]::Write("$ESC[?25l$ESC[2J$ESC[H")
    try {
        while (-not [Console]::KeyAvailable) {
            $sb = New-Object System.Text.StringBuilder
            for ($x = 0; $x -lt $w; $x++) {
                $old = [int][Math]::Floor($head[$x])
                $head[$x] += $spd[$x]
                $y = [int][Math]::Floor($head[$x])
                if ($y -eq $old) { continue }
                $L = $len[$x]
                if ($y -ge 0 -and $y -lt $h) { [void]$sb.Append("$ESC[$($y + 1);$($x + 1)H$ch$($glyphs[$rnd.Next($glyphs.Length)])") }
                $y1 = $y - 1; if ($y1 -ge 0 -and $y1 -lt $h) { [void]$sb.Append("$ESC[$($y1 + 1);$($x + 1)H$c1$($glyphs[$rnd.Next($glyphs.Length)])") }
                $y2 = $y - [int]($L / 3); if ($y2 -ge 0 -and $y2 -lt $h) { [void]$sb.Append("$ESC[$($y2 + 1);$($x + 1)H$c2$($glyphs[$rnd.Next($glyphs.Length)])") }
                $y3 = $y - [int]($L * 2 / 3); if ($y3 -ge 0 -and $y3 -lt $h) { [void]$sb.Append("$ESC[$($y3 + 1);$($x + 1)H$c3$($glyphs[$rnd.Next($glyphs.Length)])") }
                $ye = $y - $L; if ($ye -ge 0 -and $ye -lt $h) { [void]$sb.Append("$ESC[$($ye + 1);$($x + 1)H ") }
                if ($ye -gt $h) { $head[$x] = - $rnd.Next(0, $h); $spd[$x] = 0.35 + $rnd.NextDouble() * 0.9; $len[$x] = $rnd.Next(6, [Math]::Max(8, $h)) }
            }
            [Console]::Write($sb.ToString())
            [Threading.Thread]::Sleep(33)
        }
        [void][Console]::ReadKey($true)
    } finally {
        [Console]::Write("$RST$ESC[2J$ESC[H$ESC[?25h")
    }
}

# ------------------------------------------------------------------ liquid glass (classic console window)
# Frosted / tinted glass via the DWM accent API on the console window. Compiled once into the cache folder.
#   glass   = acrylic (frost + tint) | blur (frost, no tint) | clear (tint, no frost) | off
#   tint    = a preset below, 'theme', or a hex colour like 1a0f2e
#   opacity = 20..100, how much tint sits over the glass (acrylic / clear)
$GlassModes = [ordered]@{ acrylic = 4; blur = 3; clear = 2; off = 0 }
$TintPresets = [ordered]@{
    smoke = '0c0a14'; graphite = '18181c'; midnight = '0a1030'; violet = '22093a'; ocean = '03263a'
    rose = '300a1e'; ember = '2e1204'; forest = '06240f'; theme = ''
}
function Resolve-GlassMode($v) {
    if ($v -eq $true) { return 'acrylic' }
    if ($v -eq $false) { return 'off' }
    $s = "$v".ToLower()
    if ($GlassModes.Contains($s)) { return $s }
    return 'acrylic'
}
function Resolve-Tint([string]$t, $stops) {
    $t = "$t".ToLower().TrimStart('#')
    if ($t -eq 'theme') { return (Mix @(0, 0, 0) (Get-Grad $stops 0) 0.2) }
    if ($TintPresets.Contains($t) -and $TintPresets[$t]) { return (ConvertFrom-Hex $TintPresets[$t]) }
    if ($t -match '^[0-9a-f]{6}$') { return (ConvertFrom-Hex $t) }
    return (ConvertFrom-Hex $TintPresets['smoke'])
}
function Test-ClassicConsole { return -not ($env:WT_SESSION -or $env:TERM_PROGRAM) }
function Set-Glass([string]$mode, $tintRgb, [int]$opacityPct) {
    if (-not (Test-ClassicConsole)) { return }      # Windows Terminal / VS Code do their own thing
    $dll = Join-Path $CacheDir 'glass-v2.dll'
    if (-not ('GfGlass' -as [type])) {
        if (-not (Test-Path $dll)) {
            $src = @"
using System; using System.Runtime.InteropServices;
public static class GfGlass {
    [StructLayout(LayoutKind.Sequential)] struct AccentPolicy { public int State; public int Flags; public uint Tint; public int Anim; }
    [StructLayout(LayoutKind.Sequential)] struct CompAttr { public int Attr; public IntPtr Data; public int Size; }
    [DllImport("user32.dll")] static extern int SetWindowCompositionAttribute(IntPtr h, ref CompAttr d);
    [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
    // tint = 0xAABBGGRR. mode 4 = acrylic, 3 = blur, 2 = transparent tint, 0 = off.
    public static bool Apply(int mode, uint tint) {
        IntPtr h = GetConsoleWindow();
        if (h == IntPtr.Zero) return false;
        AccentPolicy a = new AccentPolicy(); a.State = mode; a.Flags = 2; a.Tint = tint;
        int sz = Marshal.SizeOf(a); IntPtr p = Marshal.AllocHGlobal(sz);
        Marshal.StructureToPtr(a, p, false);
        CompAttr d = new CompAttr(); d.Attr = 19; d.Data = p; d.Size = sz;  // WCA_ACCENT_POLICY
        SetWindowCompositionAttribute(h, ref d);
        Marshal.FreeHGlobal(p);
        return true;
    }
}
"@
            Add-Type -TypeDefinition $src -OutputAssembly $dll -OutputType Library
        }
        Add-Type -Path $dll
    }
    $code = $GlassModes[$mode]
    $pct = [Math]::Max(20, [Math]::Min(100, $opacityPct))
    if ($code -eq 0 -or ($pct -ge 100 -and $code -ne 3)) { [void][GfGlass]::Apply(0, 0); return }
    $a = [uint32][Math]::Round(255 * $pct / 100)
    $tint = ($a -shl 24) -bor ([uint32]$tintRgb[2] -shl 16) -bor ([uint32]$tintRgb[1] -shl 8) -bor [uint32]$tintRgb[0]
    [void][GfGlass]::Apply($code, [uint32]$tint)
}
function Apply-GlassFromConfig {
    try { Set-Glass (Resolve-GlassMode $Cfg.glass) (Resolve-Tint $Cfg.tint $Stops) ([int]$Cfg.opacity) } catch {}
}

# Windows Terminal shader knobs live as #defines in the .hlsl; WT reloads the file the moment it changes.
$ShaderKnobs = [ordered]@{ sheen = 'GLASS_SHEEN'; rim = 'GLASS_RIM'; refract = 'GLASS_REFRACT'; bloom = 'BLOOM_STRENGTH'; halo = 'HALO_STRENGTH'; scanlines = 'SCANLINES'; vignette = 'VIGNETTE' }
function Sync-Shader {
    $path = Join-Path $Root 'shaders\neon-glow.hlsl'
    if (-not (Test-Path $path)) { return }
    $src = [IO.File]::ReadAllText($path); $new = $src
    foreach ($k in $ShaderKnobs.Keys) {
        $v = "$($Cfg[$k])"
        if ($v -match '^\d+(\.\d+)?$') {
            if ($v -notmatch '\.') { $v += '.0' }
            $new = [regex]::Replace($new, "(#define\s+$($ShaderKnobs[$k])\s+)[\d.]+", "`${1}$v")
        }
    }
    if ($new -ne $src) { [IO.File]::WriteAllText($path, $new) }
}
function Test-WindowsTerminal {
    foreach ($p in @("$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json",
            "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json",
            "$env:LOCALAPPDATA\Microsoft\Windows Terminal\settings.json")) { if (Test-Path $p) { return $true } }
    return $false
}

function Start-GlassTune {
    $modes = @($GlassModes.Keys); $tints = @($TintPresets.Keys)
    $orig = @{ glass = (Resolve-GlassMode $Cfg.glass); tint = "$($Cfg.tint)"; opacity = [int]$Cfg.opacity }
    $st = @{ glass = $orig.glass; tint = $orig.tint; opacity = $orig.opacity }
    if ($tints -notcontains $st.tint) { $tints += $st.tint }
    $row = 0; $rows = 3; $drawn = 0
    $classic = Test-ClassicConsole
    $c0 = Fg (Get-Grad $Stops 0); $c1 = Fg (Get-Grad $Stops 0.5); $c2 = Fg (Get-Grad $Stops 1)
    [Console]::Write("$ESC[?25l")
    try {
        while ($true) {
            Set-Glass $st.glass (Resolve-Tint $st.tint $Stops) $st.opacity
            $lines = @()
            $lines += "  $ESC[1m" + (Grad-Text 'liquid glass tuner' $Stops) + "$ESC[22m$RST"
            $lines += '  ' + (Grad-Text ($HLINE * 44) $Stops) + $RST
            $tr = Resolve-Tint $st.tint $Stops
            $swatch = (Bg (Mix $tr @(255, 255, 255) 0.15)) + '      ' + $RST + (Fg $DIM) + ' #' + ('{0:x2}{1:x2}{2:x2}' -f $tr[0], $tr[1], $tr[2])
            $n = [int][Math]::Round($st.opacity / 5); $bar = ''
            for ($i = 0; $i -lt 20; $i++) { if ($i -lt $n) { $bar += (Fg (Get-Grad $Stops ($i / 19))) + $FULL } else { $bar += (Fg $DARK) + $SHADE } }
            $hint = switch ($st.glass) { 'acrylic' { 'frosted blur + tint' } 'blur' { 'frosted blur, tint/opacity ignored' } 'clear' { 'tinted, no blur' } default { 'solid window' } }
            $vals = @(
                @('mode', ("< {0,-8} >" -f $st.glass), ((Fg $DIM) + $hint)),
                @('tint', ("< {0,-8} >" -f $st.tint), $swatch),
                @('opacity', ("{0,3}%       " -f $st.opacity), $bar)
            )
            for ($i = 0; $i -lt $rows; $i++) {
                $sel = $i -eq $row
                $mark = if ($sel) { $c2 + $RAQ + ' ' } else { '  ' }
                $lc = if ($sel) { "$ESC[1m$c0" } else { $c1 }
                $vc = if ($sel) { Fg $WHITE } else { Fg $DIM }
                $lines += '  ' + $mark + $lc + $vals[$i][0].PadRight(9) + "$ESC[22m" + $vc + $vals[$i][1] + '  ' + $vals[$i][2] + $RST
            }
            $lines += ''
            $lines += '  ' + (Fg $DIM) + 'up/down pick   left/right change   enter save   esc cancel' + $RST
            if (-not $classic) { $lines += '  ' + (Fg $DIM) + '(Windows Terminal: glass changes show after saving)' + $RST }
            if ($drawn -gt 0) { [Console]::Write("$ESC[$($drawn)A") }
            foreach ($l in $lines) { [Console]::Write("`r$ESC[2K" + $l + "`n") }
            $drawn = $lines.Count

            $k = [Console]::ReadKey($true)
            $d = 0
            switch ($k.Key) {
                'UpArrow' { $row = ($row + $rows - 1) % $rows }
                'DownArrow' { $row = ($row + 1) % $rows }
                'LeftArrow' { $d = -1 }
                'RightArrow' { $d = 1 }
                'Enter' {
                    $Cfg.glass = $st.glass; $Cfg.tint = $st.tint; $Cfg.opacity = $st.opacity
                    Save-Config
                    Write-Host ('  ' + (Grad-Text 'saved' $Stops) + $RST + (Fg $DIM) + " glass=$($st.glass) tint=$($st.tint) opacity=$($st.opacity)$RST")
                    return
                }
                'Escape' {
                    Set-Glass $orig.glass (Resolve-Tint $orig.tint $Stops) $orig.opacity
                    Write-Host ((Fg $DIM) + '  cancelled, glass restored' + $RST); return
                }
            }
            if ($d -ne 0) {
                if ($row -eq 0) { $i = [Array]::IndexOf($modes, $st.glass); $st.glass = $modes[($i + $d + $modes.Count) % $modes.Count] }
                elseif ($row -eq 1) { $i = [Array]::IndexOf($tints, $st.tint); $st.tint = $tints[($i + $d + $tints.Count) % $tints.Count] }
                else { $st.opacity = [Math]::Max(20, [Math]::Min(100, $st.opacity + 5 * $d)) }
            }
        }
    } finally { [Console]::Write("$ESC[?25h$RST") }
}

# ------------------------------------------------------------------ commands
if ($Save -and -not $GlassTune -and -not $GlassChanged) {
    Save-Config
    Write-Host ("  " + (Grad-Text "saved" $Stops) + "$RST " + (Fg $DIM) + "art=$($Cfg.art) theme=$($Cfg.theme) glow=$($Cfg.glow) animate=$($Cfg.animate)$RST")
    Write-Host ((Fg $DIM) + "  (new CMD windows pick up the prompt colours; open a new one)$RST")
}

if ($RefreshIP) { [void](Update-PublicIP); return }
if ($GlassTune) { Start-GlassTune; return }
if ($GlassChanged -and -not $Startup) {
    Apply-GlassFromConfig
    if ($Save) { Save-Config }
    $keep = if ($Save) { '   saved' } else { '   (add -Save to keep it)' }
    Write-Host ((Fg $DIM) + "  glass=$(Resolve-GlassMode $Cfg.glass) tint=$($Cfg.tint) opacity=$($Cfg.opacity)$keep" + $RST)
    if (-not ($Art -or $Theme -or $Glow -ge 0)) { return }
}

if ($Help) {
    $cmds = @(
        @('gf', 'show the splash'),
        @('gf -List', 'list the arts'),
        @('gf -Themes', 'preview colour themes'),
        @('gf -Gallery', 'every art in the current theme'),
        @('gf -Art <name>', 'one-off art   (random = new each time)'),
        @('gf -Theme <name>', 'one-off theme (random = new each time)'),
        @('gf -Glow 0..3', 'neon halo strength'),
        @('gf ... -Save', 'make the options above the default'),
        @('gf -GlassTune', 'live glass tuner: arrows to adjust, enter saves'),
        @('gf -Glass <mode>', 'acrylic | blur | clear | off'),
        @('gf -Tint <name|hex>', 'smoke graphite midnight violet ocean rose ember forest theme'),
        @('gf -Opacity 20..100', 'how much tint sits over the glass'),
        @('gf -Set sheen=0.2 -Save', 'WT shader: sheen rim refract bloom halo scanlines vignette'),
        @('gf -Set mask=true -Save', 'streamer mode: hides your IPs'),
        @('gf -Set key=value -Save', 'animate, clear, tips, prompt, publicip = true/false'),
        @('gf -Rain', 'digital rain, any key quits'),
        @('gf -Refresh', 're-read hardware info (cached 24h)')
    )
    Write-Host ''
    Write-Host ("  $ESC[1m" + (Grad-Text 'g l o w f e t c h' $Stops) + $RST)
    Write-Host ('  ' + (Grad-Text ($HLINE * 46) $Stops) + $RST)
    $i = 0
    foreach ($c in $cmds) {
        Write-Host ('  ' + (Fg (Get-Grad $Stops ($i / ($cmds.Count - 1)))) + $c[0].PadRight(25) + (Fg $WHITE) + $c[1] + $RST); $i++
    }
    Write-Host ((Fg $DIM) + "`n  config: $CfgPath`n  arts:   $ArtDir$RST`n")
    return
}

if ($List) {
    Write-Host ''
    $i = 0
    foreach ($n in $ArtNames) {
        $mark = if ($n -eq $Cfg.art) { (Fg $WHITE) + " <- default" } else { '' }
        Write-Host ('  ' + (Fg (Get-Grad $Stops ($i / [Math]::Max(1, $ArtNames.Count - 1)))) + $RAQ + ' ' + $n + $mark + $RST); $i++
    }
    $rm = if ($Cfg.art -eq 'random') { (Fg $WHITE) + " <- default" } else { '' }
    Write-Host ('  ' + (Fg $DIM) + $RAQ + ' random' + $rm + $RST)
    Write-Host ((Fg $DIM) + "`n  gf -Art <name>        try one`n  gf -Art <name> -Save  keep it$RST`n")
    return
}

if ($Themes) {
    Write-Host ''
    foreach ($t in $ThemeDefs.Keys) {
        $s = Get-Stops $t
        $bar = ''; for ($i = 0; $i -lt 40; $i++) { $bar += (Fg (Get-Grad $s ($i / 39))) + $FULL }
        $mark = if ($t -eq $Cfg.theme) { (Fg $WHITE) + ' <- current' } else { '' }
        Write-Host ('  ' + "$ESC[1m" + (Fg (Get-Grad $s 0)) + $t.PadRight(11) + "$ESC[22m" + $bar + $mark + $RST)
    }
    Write-Host ((Fg $DIM) + "`n  gf -Theme <name> -Save   (or random)$RST`n")
    return
}

if ($Gallery) {
    foreach ($n in $ArtNames) {
        $r = Get-ArtRender $n $Stops $ThemeName ([int]$Cfg.glow)
        Write-Host ("`n   $ESC[1m" + (Grad-Text $n $Stops) + $RST)
        foreach ($l in $r.Lines) { [Console]::WriteLine($l) }
    }
    return
}

if ($Rain) { Start-Rain $Stops; return }

# ------------------------------------------------------------------ the splash
if ($Startup) { Apply-GlassFromConfig }

if ($Startup -and $Cfg.clear) {
    if ($Host.Name -eq 'ConsoleHost' -and -not $env:WT_SESSION) {
        $bi = [int]$Host.UI.RawUI.BackgroundColor
        $ai = ($bi -band 8) -bor (($bi -band 1) -shl 2) -bor ($bi -band 2) -bor (($bi -band 4) -shr 2)   # console -> ANSI index
        if ($bi -ne 0) { [Console]::Write("$ESC]4;$ai;rgb:00/00/00$ESC\") }
    }
    [Console]::Write("$ESC[0m$ESC[2J$ESC[3J$ESC[H")
}

$winW = 120
try { $winW = [Console]::WindowWidth } catch {}
$artR = Get-ArtRender $ArtName $Stops $ThemeName ([int]$Cfg.glow)
$stacked = ($winW - $artR.Width - 12) -lt 34
$maxVal = if ($stacked) { $winW - 14 } else { $winW - $artR.Width - 13 }
$info = Build-Info $Stops $maxVal

$lines = New-Object System.Collections.Generic.List[string]
if ($stacked) {
    foreach ($l in $artR.Lines) { $lines.Add($l) }
    foreach ($l in $info) { $lines.Add('  ' + $l) }
} else {
    $infoTop = 1
    $artTop = 0
    if ($artR.Height -lt $info.Count + $infoTop) { $artTop = [int][Math]::Floor(($info.Count + $infoTop - $artR.Height) / 2) }
    $total = [Math]::Max($artR.Height + $artTop, $info.Count + $infoTop)
    $blank = ' ' * $artR.Width
    for ($y = 0; $y -lt $total; $y++) {
        $ai = $y - $artTop
        $left = if ($ai -ge 0 -and $ai -lt $artR.Height) { $artR.Lines[$ai] } else { $blank }
        $ii = $y - $infoTop
        $right = if ($ii -ge 0 -and $ii -lt $info.Count) { ' ' + $info[$ii] } else { '' }
        $lines.Add($left + $right)
    }
}
if ($Cfg.tips) {
    $tip = $Tips | Get-Random
    $pad = if ($stacked) { '  ' } else { ' ' * ($artR.Width + 1) }
    $lines.Add('')
    $lines.Add($pad + (Fg (Get-Grad $Stops 1)) + $RAQ + ' ' + (Fg $DIM) + 'tip: ' + $tip + $RST)
}

$animate = $Cfg.animate -and -not $NoAnim
$sbAll = New-Object System.Text.StringBuilder
foreach ($l in $lines) {
    if ($animate) { [Console]::Write($l + $RST + "`r`n"); [Threading.Thread]::Sleep(9) }
    else { [void]$sbAll.Append($l).Append($RST).Append("`r`n") }
}
if (-not $animate) { [Console]::Write($sbAll.ToString()) }
[Console]::Write("$RST`r`n")
