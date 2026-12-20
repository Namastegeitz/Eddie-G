# FLOWSMITH Filer: installs for this Windows user only (no administrator rights, no open ports).
#  1. checks Node.js 18+ (asks before installing it)       4. starts it at sign-in (hidden) and now
#  2. copies the filer to %LOCALAPPDATA%\FLOWSMITH Filer    5. puts "FLOWSMITH Dashboard" on the Desktop
#  3. finds your Desktop and Downloads                     6. optional: pairs this computer with the relay
$ErrorActionPreference = "Stop"
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path          # ...\app\filer\windows
$Src = (Resolve-Path (Join-Path $Here "..\..")).Path               # ...\app
$Home_ = Join-Path $env:LOCALAPPDATA "FLOWSMITH Filer"
$App = Join-Path $Home_ "app"
function Say($t) { Write-Host $t }
function Head($t) { Write-Host ""; Write-Host "== $t ==" -ForegroundColor Cyan }

Head "FLOWSMITH Filer setup"
Say "Files every Flow Music song you download into Desktop > Flow Music Albums > album > song."

# 1. Node.js
Head "1. Node.js"
$node = (Get-Command node -ErrorAction SilentlyContinue).Source
$ok = $false
if ($node) { $v = (& $node -v) -replace "^v", ""; if ([int]($v.Split(".")[0]) -ge 18) { $ok = $true; Say "Node.js $v found." } }
if (-not $ok) {
  Say "The filer needs Node.js (free, from the OpenJS Foundation). It isn't on this computer yet."
  Say "YOUR DECISION: install Node.js LTS now with winget? Windows will ask 'Do you want to allow this app to make changes?' once: click Yes."
  $a = Read-Host "Type Y to install it, or N to stop"
  if ($a -notmatch "^[Yy]") { Say "Stopped. Install Node.js LTS from https://nodejs.org, then run this installer again."; exit 1 }
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Say "winget isn't available. Install Node.js LTS from https://nodejs.org, then run this installer again."; exit 1 }
  winget install -e --id OpenJS.NodeJS.LTS --accept-source-agreements --accept-package-agreements
  $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")
  $node = (Get-Command node -ErrorAction SilentlyContinue).Source
  if (-not $node) { Say "Node.js was installed but this window can't see it yet. Close this window and double-click the installer again."; exit 1 }
}

# 2. copy the filer
Head "2. Copying the filer"
& (Join-Path $Here "stop.ps1") -Quiet 2>$null
New-Item -ItemType Directory -Force -Path $App | Out-Null
Copy-Item -Path (Join-Path $Src "*") -Destination $App -Recurse -Force
Say "Copied to $App"

# 3. settings
Head "3. Finding your Desktop and Downloads"
$setup = & $node (Join-Path $App "filer\agent.mjs") setup --home $Home_ | Out-String
$cfg = $setup | ConvertFrom-Json
Say "Desktop:   $($cfg.desktop)"
Say "Downloads: $($cfg.downloads -join ', ')"
Say "Songs go to: $($cfg.folder)"

# 4. start at sign-in (hidden) and now
Head "4. Starting it (and at every sign-in)"
$startup = [Environment]::GetFolderPath("Startup")
$ws = New-Object -ComObject WScript.Shell
$lnk = $ws.CreateShortcut((Join-Path $startup "FLOWSMITH Filer.lnk"))
$lnk.TargetPath = (Get-Command powershell).Source
$lnk.Arguments = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$App\filer\windows\start.ps1`""
$lnk.WindowStyle = 7
$lnk.Description = "FLOWSMITH Filer: files Flow Music downloads into Desktop > Flow Music Albums"
$lnk.Save()
& (Join-Path $App "filer\windows\start.ps1")
Start-Sleep -Seconds 3

# 5. the dashboard app on the Desktop
Head "5. FLOWSMITH Dashboard on your Desktop"
$browser = @(
  "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
  "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
  "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe",
  "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
  "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
$desk = $cfg.desktop
$d = $ws.CreateShortcut((Join-Path $desk "FLOWSMITH Dashboard.lnk"))
if ($browser) { $d.TargetPath = $browser; $d.Arguments = "--app=$($cfg.dashboard) --window-size=1100,900" }
else { $d.TargetPath = $cfg.dashboard }
$d.IconLocation = "$App\filer\windows\flowsmith.ico"
$d.Description = "FLOWSMITH Dashboard: your albums, live"
$d.Save()
Say "Made 'FLOWSMITH Dashboard' on your Desktop. Opening it now..."
if ($browser) { Start-Process $browser "--app=$($cfg.dashboard) --window-size=1100,900" } else { Start-Process $cfg.dashboard }

# 6. optional: the remote connector
Head "6. Songs from Claude sessions anywhere (optional)"
Say "Pairing lets Claude sessions send songs to this computer from anywhere. The filer only calls out (no door is opened"
Say "on this computer), files are sealed so only this computer can open them, and you can switch it off at any time."
$p = Read-Host "YOUR DECISION: pair now? Type Y to pair, or N to skip (you can run 'Pair FLOWSMITH Filer' later)"
if ($p -match "^[Yy]") {
  & $node (Join-Path $App "filer\agent.mjs") pair --home $Home_
  & (Join-Path $App "filer\windows\stop.ps1") -Quiet
  & (Join-Path $App "filer\windows\start.ps1")
}

Head "Done"
Say "The filer is running. New Flow Music downloads land in Desktop > Flow Music Albums > album > song > Review."
Say "Keep or dispose them on the FLOWSMITH Dashboard (the shortcut on your Desktop)."
Say "To stop it: Start menu > Run > powershell -File `"$App\filer\windows\stop.ps1`""
