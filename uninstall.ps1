<#
  Removes every hook install.ps1 added and restores the values it found before.
    powershell -ExecutionPolicy Bypass -File uninstall.ps1
#>
$ErrorActionPreference = 'Continue'
$StateDir = Join-Path $env:LOCALAPPDATA 'glowfetch'
$StatePath = Join-Path $StateDir 'install-state.txt'
$state = @{}
if (Test-Path $StatePath) { foreach ($l in [IO.File]::ReadAllLines($StatePath)) { $i = $l.IndexOf('='); if ($i -gt 0) { $state[$l.Substring(0, $i)] = $l.Substring($i + 1) } } }
function Say($msg) { Write-Host "  > $msg" }

function Restore-Reg($path, $name, $type) {
    if (-not $state.ContainsKey($name)) { return }
    $v = $state[$name]
    if ($v -eq '<none>') { Remove-ItemProperty $path -Name $name -ErrorAction SilentlyContinue }
    else { Set-ItemProperty $path -Name $name -Value $v -Type $type }
}

# CMD
$cp = 'HKCU:\Software\Microsoft\Command Processor'
$cur = (Get-ItemProperty $cp -Name AutoRun -ErrorAction SilentlyContinue).AutoRun
if ($cur -and $cur -match 'glowfetch') {
    if ($state.ContainsKey('AutoRun')) { Restore-Reg $cp 'AutoRun' String } else { Remove-ItemProperty $cp -Name AutoRun }
    Say 'removed CMD AutoRun hook'
}
if ($state.ContainsKey('PROMPT')) {
    $v = $state['PROMPT']; if ($v -eq '<none>') { $v = $null }
    [Environment]::SetEnvironmentVariable('PROMPT', $v, 'User')
    Say 'restored CMD prompt'
}

# PowerShell execution policy (only if the installer changed it)
if ($state.ContainsKey('ExecutionPolicy')) {
    try { Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy $state['ExecutionPolicy'] -Force -ErrorAction Stop; Say "restored execution policy ($($state['ExecutionPolicy']))" } catch {}
}

# console
Restore-Reg 'HKCU:\Console' 'VirtualTerminalLevel' DWord
Restore-Reg 'HKCU:\Console' 'WindowAlpha' DWord

# PowerShell profiles
$docs = [Environment]::GetFolderPath('MyDocuments')
foreach ($p in @((Join-Path $docs 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1'), (Join-Path $docs 'PowerShell\Microsoft.PowerShell_profile.ps1'))) {
    if (-not (Test-Path $p)) { continue }
    $t = [IO.File]::ReadAllText($p)
    if ($t -notmatch '# >>> glowfetch >>>') { continue }
    $t = [regex]::Replace($t, '(?s)\r?\n?# >>> glowfetch >>>.*?# <<< glowfetch <<<\r?\n?', "`r`n").Trim()
    if ($t) { [IO.File]::WriteAllText($p, $t + "`r`n", (New-Object System.Text.UTF8Encoding $true)) } else { Remove-Item $p }
    Say "unhooked $p"
}

# Windows Terminal: put the pre-glowfetch settings back
foreach ($wt in @(
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json",
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json",
        "$env:LOCALAPPDATA\Microsoft\Windows Terminal\settings.json")) {
    $bak = "$wt.glowfetch-backup"
    if (Test-Path $bak) { Copy-Item $bak $wt -Force; Remove-Item $bak; Say "restored $wt" }
}

Remove-Item $StatePath -ErrorAction SilentlyContinue
Remove-Item (Join-Path $StateDir 'art-*.txt'), (Join-Path $StateDir 'static.txt') -ErrorAction SilentlyContinue
Say 'glowfetch removed. Open a new window to see the old look.'
