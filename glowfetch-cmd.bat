@rem glowfetch CMD hook - registered as the Command Processor AutoRun by install.ps1.
@rem cmd.exe runs AutoRun for EVERY instance, including "cmd /c ..." from scripts and tools,
@rem so bail out unless this is a plain interactive prompt.
@setlocal EnableDelayedExpansion
@set "_gf=!CMDCMDLINE!"
@if not "!_gf:/c=!"=="!_gf!" (endlocal & goto :eof)
@if not "!_gf:/k=!"=="!_gf!" (endlocal & goto :eof)
@endlocal
@doskey gf=powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0glowfetch.ps1" -Shell cmd $*
@doskey glowfetch=powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0glowfetch.ps1" -Shell cmd $*
@powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0glowfetch.ps1" -Startup -Shell cmd
