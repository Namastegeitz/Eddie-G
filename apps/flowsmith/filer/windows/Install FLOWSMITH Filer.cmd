@echo off
rem FLOWSMITH Filer installer for Windows. Double-click this file (after "Extract All").
rem It runs install.ps1 next to it; nothing needs administrator rights unless Node.js has to be installed.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0app\filer\windows\install.ps1"
echo.
pause
