@echo off
rem Copies the game's screenshots from the USB-connected phone into the issues folder.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0toolchain\scripts\pull-issues.ps1"
pause
