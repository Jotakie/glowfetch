<#
  glowfetch PowerShell hook - dot-sourced from your $PROFILE by install.ps1.
  Shows the splash on interactive start, adds `gf` / `glowfetch`, a neon two-line prompt
  and neon PSReadLine colours. ASCII only on purpose (PS 5.1 reads BOM-less files as ANSI).
#>
$global:GF_Root = Split-Path -Parent $MyInvocation.MyCommand.Path

function global:glowfetch { & (Join-Path $global:GF_Root 'glowfetch.ps1') @args }
Set-Alias -Name gf -Value glowfetch -Scope Global -Force

# ---- only decorate real interactive console sessions -------------------------------
$__gf_interactive = $Host.Name -eq 'ConsoleHost'
foreach ($__a in ([Environment]::GetCommandLineArgs() | Select-Object -Skip 1)) {
    if ($__a -match '^[-/](c|command|f|file|e|ec|encodedcommand|noni|noninteractive)$') { $__gf_interactive = $false }
}
if ([Console]::IsOutputRedirected) { $__gf_interactive = $false }
if ($env:GF_FORCE_INTERACTIVE) { $__gf_interactive = $true }      # used by tools/showcase

$__gf_cfg = $null
try { $__gf_cfg = [IO.File]::ReadAllText((Join-Path $global:GF_Root 'config.json')) } catch {}

# The splash runs on the first prompt draw instead of inside the profile, so PowerShell never
# prints its "Loading personal and system profiles took ...ms" note, and the screen clear also
# wipes the startup banner.
$global:__gf_splash = $__gf_interactive
function global:__gf_first {
    if ($global:__gf_splash) {
        $global:__gf_splash = $false; glowfetch -Startup
        if (Get-Command __gf_colors -ErrorAction SilentlyContinue) { __gf_colors }
    }
}
if ($__gf_interactive -and $__gf_cfg -and $__gf_cfg -match '"prompt"\s*:\s*false') {
    function global:prompt { __gf_first; "PS $($executionContext.SessionState.Path.CurrentLocation)$('>' * ($nestedPromptLevel + 1)) " }
}

if (-not $global:GF_Stops) { $global:GF_Stops = @(@(255, 43, 214), @(177, 77, 255), @(0, 229, 255)) }

if ($__gf_interactive -and -not ($__gf_cfg -and $__gf_cfg -match '"prompt"\s*:\s*false')) {

    function global:__gf_grad([double]$t) {
        $s = $global:GF_Stops
        if ($t -lt 0) { $t = 0 } elseif ($t -gt 1) { $t = 1 }
        $n = $s.Count - 1; $p = $t * $n; $i = [int][Math]::Floor($p); if ($i -ge $n) { $i = $n - 1 }
        $f = $p - $i; $a = $s[$i]; $b = $s[$i + 1]
        return "$([char]27)[38;2;$([int]($a[0] + ($b[0] - $a[0]) * $f));$([int]($a[1] + ($b[1] - $a[1]) * $f));$([int]($a[2] + ($b[2] - $a[2]) * $f))m"
    }

    function global:__gf_branch {
        $d = (Get-Location).ProviderPath
        if ((Get-Location).Provider.Name -ne 'FileSystem') { return '' }
        while ($d) {
            $g = Join-Path $d '.git'
            if (Test-Path -LiteralPath $g -PathType Container) { $head = Join-Path $g 'HEAD'; break }
            if (Test-Path -LiteralPath $g -PathType Leaf) {
                $line = Get-Content -LiteralPath $g -TotalCount 1
                if ($line -match '^gitdir:\s*(.+)$') { $gd = $Matches[1]; if (-not [IO.Path]::IsPathRooted($gd)) { $gd = Join-Path $d $gd }; $head = Join-Path $gd 'HEAD' }
                break
            }
            $d = Split-Path -Parent $d
        }
        if (-not $head -or -not (Test-Path -LiteralPath $head)) { return '' }
        $h = Get-Content -LiteralPath $head -TotalCount 1
        if ($h -match '^ref: refs/heads/(.+)$') { return $Matches[1] }
        return $h.Substring(0, [Math]::Min(7, $h.Length))
    }

    $global:__gf_lastId = -1
    function global:prompt {
        $ok = $?
        __gf_first
        $E = [char]27
        try {
            $w = $Host.UI.RawUI.WindowSize.Width - 1
            $H = [string][char]0x2500
            $dim = "$E[38;2;98;100;122m"; $wht = "$E[38;2;236;236;246m"

            $path = $ExecutionContext.SessionState.Path.CurrentLocation.Path
            if ($path.StartsWith($HOME, [StringComparison]::OrdinalIgnoreCase)) { $path = '~' + $path.Substring($HOME.Length) }
            $user = $env:USERNAME.ToLower(); $hn = $env:COMPUTERNAME.ToLower()
            $br = __gf_branch

            # right side: last command duration + clock
            $right = (Get-Date).ToString('HH:mm:ss')
            $rightC = $dim + $right
            $hist = Get-History -Count 1
            if ($hist -and $hist.Id -ne $global:__gf_lastId) {
                $global:__gf_lastId = $hist.Id
                $dur = ($hist.EndExecutionTime - $hist.StartExecutionTime).TotalSeconds
                if ($dur -ge 0.5) {
                    $ds = if ($dur -ge 60) { '{0}m{1:00}s' -f [int][Math]::Floor($dur / 60), [int]($dur % 60) } else { '{0:0.0}s' -f $dur }
                    $right = "$ds $H $right"; $rightC = (__gf_grad 0.5) + $ds + ' ' + $dim + $H + ' ' + $right.Substring($ds.Length + 3)
                }
            }
            if (-not $ok) { $right = "failed $H $right"; $rightC = "$E[38;2;255;70;90mfailed " + $dim + $H + ' ' + $rightC }

            $left = "$([char]0x250C)$H $user@$hn $H $path "
            $leftC = (__gf_grad 0) + [char]0x250C + $H + ' ' + "$E[1m" + (__gf_grad 0.1) + $user + "$E[22m" + $dim + '@' + (__gf_grad 0.35) + $hn + ' ' +
                     (__gf_grad 0.45) + $H + ' ' + $wht + $path + ' '
            if ($br) { $left += "$H git:$br "; $leftC += (__gf_grad 0.6) + $H + ' ' + (__gf_grad 1) + 'git:' + $br + ' ' }

            # fill the gap with a gradient rule, like a neon tube across the window
            $gap = $w - $left.Length - $right.Length - 1
            $sb = New-Object System.Text.StringBuilder
            [void]$sb.Append($leftC)
            if ($gap -gt 0) {
                for ($i = 0; $i -lt $gap; $i++) { [void]$sb.Append((__gf_grad (($left.Length + $i) / $w))).Append($H) }
                [void]$sb.Append(' ').Append($rightC)
            }
            $arrow = if ($ok) { (__gf_grad 1) } else { "$E[38;2;255;70;90m" }
            [void]$sb.Append("$E[0m`n").Append((__gf_grad 0)).Append([char]0x2514).Append($H).Append($arrow).Append([char]0x00BB).Append("$E[0m ")
            return $sb.ToString()
        } catch {
            return "PS $($executionContext.SessionState.Path.CurrentLocation)> "
        }
    }

    # neon syntax colours while typing (PSReadLine 2.x accepts escape sequences)
    function global:__gf_colors { try {
        $E = [char]27
        $c0 = __gf_grad 0; $c1 = __gf_grad 0.5; $c2 = __gf_grad 1
        Set-PSReadLineOption -Colors @{
            Command   = "$E[1m$c2"
            Parameter = $c1
            Operator  = $c1
            Variable  = $c0
            String    = "$E[38;2;255;214;120m"
            Number    = "$E[38;2;255;170;90m"
            Member    = $c2
            Type      = $c1
            Keyword   = "$E[1m$c0"
            Comment   = "$E[38;2;98;100;122m"
            Default   = "$E[38;2;236;236;246m"
        } -ErrorAction Stop
    } catch {} }
    __gf_colors
}
Remove-Variable __gf_interactive, __gf_cfg, __a -ErrorAction SilentlyContinue
