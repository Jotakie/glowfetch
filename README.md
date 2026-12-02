<div align="center">

# ✦ glowfetch

**A neon system-info splash and liquid-glass windows for CMD & PowerShell on Windows.**

Open a terminal → glowing art, your specs, a neon prompt, all on frosted glass.

![glowfetch](docs/hero.png)

</div>

## ⚡ Install (one line)

**PowerShell**

```powershell
irm https://raw.githubusercontent.com/Jotakie/glowfetch/main/get.ps1 | iex
```

**CMD**

```bat
powershell -c "irm https://raw.githubusercontent.com/Jotakie/glowfetch/main/get.ps1 | iex"
```

Then open a new CMD or PowerShell window. Installs for your user only (no admin), into `%LOCALAPPDATA%\Programs\glowfetch`.
Run the same line again to update.

## ✨ What you get

- 🎨 **10 arts × 13 themes**: gradient pixel art with a soft neon halo. Pick one or let it roll a random one each time.
- 🧊 **Liquid glass**: frosted acrylic blur with a tint you choose, live-tunable.
- 📊 **System info**: OS, CPU, GPU, RAM and disk bars, uptime, display, local and public IP.
- 💜 **Neon prompt** in both shells, with path, git branch, clock, last-command time, and a red arrow when a command fails.
- 🙈 **Streamer mode** hides your IPs.
- 🌧️ **Digital rain**, because why not.
- ⚡ **Fast**: about 75 ms per splash, and the public IP is fetched in the background.
- 🧹 The Microsoft copyright banner is gone.

## 🖼️ Showcase

**Arts & themes**

![arts](docs/arts.png)

**Liquid glass modes**

![glass](docs/glass.png)

| Live glass tuner: `gf -GlassTune` | All themes: `gf -Themes` |
|---|---|
| ![tuner](docs/tuner.png) | ![themes](docs/themes.png) |

**Digital rain: `gf -Rain`**

![rain](docs/rain.png)

## 🕹️ Commands

`gf` works in both CMD and PowerShell. Add `-Save` to anything to make it the default.

| Command | What it does |
|---|---|
| `gf` | show the splash |
| `gf -List` · `gf -Themes` · `gf -Gallery` | browse arts and themes |
| `gf -Art skull -Theme blood -Save` | change art and theme (`random` works too) |
| `gf -GlassTune` | tune the glass live with the arrow keys |
| `gf -Glass acrylic\|blur\|clear\|off` | glass mode |
| `gf -Tint violet` · `gf -Opacity 70` | glass tint (preset or hex) and strength |
| `gf -Glow 0..3` | neon halo strength |
| `gf -Set mask=true -Save` | streamer mode (hide IPs) |
| `gf -Rain` | digital rain (any key quits) |
| `gf -Help` | everything else |

**Your own art:** drop a `.txt` into the `arts` folder. For pixel art, make the first line `#px` and draw with `#` and `.`.

## 🖥️ Windows Terminal

In Windows Terminal, glowfetch also installs a GPU shader that makes **every character glow** and adds a glass sheen,
plus acrylic and a neon colour scheme. If you install Windows Terminal later, just run the install line again.

## 🗑️ Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\Programs\glowfetch\uninstall.ps1"
```

This restores your old prompt, profile and settings.

<details>
<summary>What the installer changes</summary>

- `HKCU\Console\VirtualTerminalLevel = 1`: colours in every console window
- `HKCU\Software\Microsoft\Command Processor\AutoRun`: runs glowfetch in **interactive** CMD only (`cmd /c` from scripts stays silent)
- `HKCU\Environment\PROMPT`: neon CMD prompt
- one marked line in your PowerShell profile
- the PowerShell execution policy for your user is set to `RemoteSigned`, but only if it was blocking profiles
- Windows Terminal `settings.json`, if installed (a backup is kept)

The uninstaller puts all of these back.
</details>

---

<div align="center">

#windows #powershell #cmd #terminal #neofetch #fetch #ricing #customization #ascii #pixelart #neon #glassmorphism #acrylic #synthwave #cli

</div>
