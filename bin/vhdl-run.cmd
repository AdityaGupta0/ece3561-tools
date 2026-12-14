@echo off
rem vhdl-run.cmd - Windows entry point for vhdl-run. Starts vhdl-run-win.ps1
rem (in the same folder) without needing a PowerShell execution-policy change.
rem Part of the ECE 3561 tooling.
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0vhdl-run-win.ps1" %*
exit /b %ERRORLEVEL%
