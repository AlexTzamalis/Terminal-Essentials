@echo off
rem Terminal Essentials: double-click to set up this PC.
rem Runs the local install.ps1 when it sits next to this file, otherwise the latest one from GitHub.
setlocal
if exist "%~dp0install.ps1" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
) else (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/AlexTzamalis/Terminal-Essentials/main/install.ps1 | iex"
)
echo.
pause
