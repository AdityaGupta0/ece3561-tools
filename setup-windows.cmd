@echo off
rem ECE 3561 - VHDL tools setup for a personal Windows PC (no admin rights needed).
rem Double-click this file. It runs setup-windows.ps1 from the same folder.
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup-windows.ps1" %*
echo.
pause
