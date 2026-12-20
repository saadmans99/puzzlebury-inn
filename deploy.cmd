@echo off
rem Double-click (or run) to build the game and launch it on the USB-connected phone.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0toolchain\scripts\deploy.ps1" %*
pause
