<#
  Generates the procedural pixel-art files in ..\arts (sun, planet, heart, windows).
  Pixel art format: first line "#px", then rows where '#' = lit pixel, anything else = dark.
  Two pixel rows become one text line (half-block characters), so pixels come out square.
  Run:  powershell -ExecutionPolicy Bypass -File tools\make-arts.ps1
#>
$out = Join-Path (Split-Path -Parent $PSScriptRoot) 'arts'
New-Item -ItemType Directory -Force -Path $out | Out-Null

function Save-Px([string]$name, [int]$w, [int]$h, [scriptblock]$lit) {
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('#px')
    for ($y = 0; $y -lt $h; $y++) {
        $sb = New-Object System.Text.StringBuilder
        for ($x = 0; $x -lt $w; $x++) {
            if (& $lit $x $y) { [void]$sb.Append('#') } else { [void]$sb.Append('.') }
        }
        $lines.Add($sb.ToString())
    }
    [IO.File]::WriteAllLines((Join-Path $out "$name.txt"), $lines)
    Write-Host "wrote $name ($w x $h px)"
}

# --- synthwave sun over a perspective grid -------------------------------------------
Save-Px 'sun' 38 31 {
    param($x, $y)
    $cx = 18.5; $cy = 12; $r = 12.2; $hz = 22
    if ($y -lt $hz) {
        $d = [Math]::Sqrt(($x - $cx) * ($x - $cx) + ($y - $cy) * ($y - $cy))
        if ($d -gt $r) { return $false }
        $k = $y - 13
        if ($k -ge 0 -and @(0, 3, 4, 7, 8) -contains $k) { return $false }
        return $true
    }
    # floor: horizon + receding lines, each on its own text row half so they stay crisp
    if (@($hz, 25, 29) -contains $y) { return $true }
    if ($y -gt $hz) {
        foreach ($k in @(-3, -2, -1, 1, 2, 3)) {
            $lx = [Math]::Floor($cx + $k * 0.9 * ($y - $hz) + $k * 2.5)
            if ($lx -eq $x) { return $true }
        }
        if ($x -eq 18 -or $x -eq 19) { return $true }
    }
    return $false
}

# --- ringed planet with dithered shading and a few stars -----------------------------
Save-Px 'planet' 42 28 {
    param($x, $y)
    $cx = 21; $cy = 14; $r = 8.6
    $stars = @('2,1', '38,3', '6,24', '35,25', '30,0', '1,12', '40,16', '12,4')
    if ($stars -contains "$x,$y") { return $true }
    $a = -0.32
    $dx = $x - $cx; $dy = $y - $cy
    $u = $dx * [Math]::Cos($a) - $dy * [Math]::Sin($a)
    $v = $dx * [Math]::Sin($a) + $dy * [Math]::Cos($a)
    $e = ($u / 19.5) * ($u / 19.5) + ($v / 5.2) * ($v / 5.2)
    $inSphere = ($dx * $dx + $dy * $dy) -le ($r * $r)
    $onRing = ($e -ge 0.72 -and $e -le 1.0) -and -not ($e -ge 0.84 -and $e -le 0.88)
    $front = $v -gt 0
    if ($onRing -and ($front -or -not $inSphere)) { return $true }
    if ($inSphere) {
        if ($front -and $e -ge 0.60 -and $e -lt 0.72) { return $false }   # shadow gap in front of the ring
        if (($dx + $dy) -gt ($r * 0.75)) { return (($x + $y) % 2) -eq 0 } # dithered night side
        return $true
    }
    return $false
}

# --- heart ----------------------------------------------------------------------------
Save-Px 'heart' 30 26 {
    param($x, $y)
    $fx = ($x - 14.5) / 11.0
    $fy = (11.5 - $y) / 10.5
    $q = $fx * $fx + $fy * $fy - 1
    $in = ($q * $q * $q - $fx * $fx * $fy * $fy * $fy) -le 0
    if (-not $in) { return $false }
    # glossy highlight
    $hx = $x - 8; $hy = $y - 5
    if (($hx * $hx + $hy * $hy * 1.6) -le 5 -and ($hx * $hx + $hy * $hy * 1.6) -ge 1.5) { return $false }
    return $true
}

# --- four-pane window in perspective ----------------------------------------------------
Save-Px 'windows' 32 30 {
    param($x, $y)
    if ($x -eq 14 -or $x -eq 15 -or $x -eq 16) { return $false }
    $t = $x / 31.0
    $top = 4.5 - 4.5 * $t
    $bot = 25.5 + 4.5 * $t
    if ($y -lt $top -or $y -gt $bot) { return $false }
    $mid = ($top + $bot) / 2
    if ([Math]::Abs($y - $mid) -lt 1.2) { return $false }
    return $true
}
