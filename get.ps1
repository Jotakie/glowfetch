# glowfetch one-line installer / updater
#   PowerShell:  irm https://raw.githubusercontent.com/Jotakie/glowfetch/main/get.ps1 | iex
#   CMD:         powershell -c "irm https://raw.githubusercontent.com/Jotakie/glowfetch/main/get.ps1 | iex"
# Downloads the repo into %LOCALAPPDATA%\Programs\glowfetch (no admin) and runs install.ps1.
# Running it again updates in place and keeps your config.json.
& {
    $ErrorActionPreference = 'Stop'
    $repo = 'Jotakie/glowfetch'
    $dest = Join-Path $env:LOCALAPPDATA 'Programs\glowfetch'
    $tmp  = Join-Path $env:TEMP ('glowfetch-' + [guid]::NewGuid().ToString('N'))
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}

    Write-Host "`n  downloading glowfetch from github.com/$repo ..."
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    try {
        $zip = Join-Path $tmp 'glowfetch.zip'
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest "https://github.com/$repo/archive/refs/heads/main.zip" -OutFile $zip -UseBasicParsing
        Expand-Archive -Path $zip -DestinationPath $tmp -Force
        $src = Get-ChildItem $tmp -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'glowfetch.ps1') } | Select-Object -First 1
        if (-not $src) { throw 'download did not contain glowfetch.ps1' }

        $keep = $null
        $cfg = Join-Path $dest 'config.json'
        if (Test-Path $cfg) { $keep = [IO.File]::ReadAllText($cfg) }
        if (Test-Path (Join-Path $dest 'glowfetch.ps1')) { Remove-Item $dest -Recurse -Force }
        New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
        Move-Item $src.FullName $dest
        if ($keep) { [IO.File]::WriteAllText($cfg, $keep) }
        Get-ChildItem $dest -Recurse -File | Unblock-File
    } finally {
        Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }

    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dest 'install.ps1')
}
