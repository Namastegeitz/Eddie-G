@echo off
rem Pairs this computer with the FLOWSMITH relay: shows a code; tell Claude "approve FLOWSMITH pairing code ..."
node "%LOCALAPPDATA%\FLOWSMITH Filer\app\filer\agent.mjs" pair --home "%LOCALAPPDATA%\FLOWSMITH Filer"
powershell -NoProfile -ExecutionPolicy Bypass -File "%LOCALAPPDATA%\FLOWSMITH Filer\app\filer\windows\stop.ps1" -Quiet
powershell -NoProfile -ExecutionPolicy Bypass -File "%LOCALAPPDATA%\FLOWSMITH Filer\app\filer\windows\start.ps1"
pause
