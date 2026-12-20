# FLOWSMITH Filer: installs for this Windows user only (no administrator rights, no open ports).
#  1. checks Node.js 18+ (asks before installing it)       4. starts it at sign-in (hidden) and now
#  2. copies the filer to %LOCALAPPDATA%\FLOWSMITH Filer    5. puts "FLOWSMITH Dashboard" in the Start menu (not the Desktop)
#  3. finds your Desktop and Downloads                     6. pairs this computer with the relay (kept if already paired)
# Running it again updates the filer and keeps its pairing, settings and records. The Desktop only ever gets
# Flow Music Albums > album > song > songs; everything else lives in %LOCALAPPDATA%\FLOWSMITH Filer.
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

# 5. the dashboard app in the Start menu (the Desktop stays for songs only)
Head "5. FLOWSMITH Dashboard in the Start menu"
$browser = @(
  "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
  "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
  "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe",
  "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
  "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
$programs = [Environment]::GetFolderPath("Programs")
$d = $ws.CreateShortcut((Join-Path $programs "FLOWSMITH Dashboard.lnk"))
if ($browser) { $d.TargetPath = $browser; $d.Arguments = "--app=$($cfg.dashboard) --window-size=1100,900" }
else { $d.TargetPath = $cfg.dashboard }
$d.IconLocation = "$App\filer\windows\flowsmith.ico"
$d.Description = "FLOWSMITH Dashboard: your albums, live"
$d.Save()
# the 0.1 installer put the dashboard on the Desktop: that shortcut (ours only) moves out
$old = Join-Path $cfg.desktop "FLOWSMITH Dashboard.lnk"
if (Test-Path $old) {
  $o = $ws.CreateShortcut($old)
  if ($o.Description -like "FLOWSMITH Dashboard*" -or $o.Arguments -like "*127.0.0.1:47321*" -or $o.TargetPath -like "*127.0.0.1:47321*") { Remove-Item $old -Force; Say "Took the old FLOWSMITH Dashboard shortcut off your Desktop." }
}
Say "Start menu > FLOWSMITH Dashboard. Opening it now..."
if ($browser) { Start-Process $browser "--app=$($cfg.dashboard) --window-size=1100,900" } else { Start-Process $cfg.dashboard }

# 6. the remote connector (kept when this computer is already paired)
Head "6. Songs and instructions from Claude sessions anywhere"
$conf = Get-Content (Join-Path $Home_ "config.json") -Raw | ConvertFrom-Json
if ($conf.relay -and $conf.relay.deviceId) {
  Say "Already paired ($($conf.relay.deviceId)): kept. Nothing to do here."
} else {
  Say "Pairing lets Claude sessions send songs to this computer from anywhere. The filer only calls out (no door is opened"
  Say "on this computer), files are sealed so only this computer can open them, and you can switch it off at any time."
  $p = Read-Host "YOUR DECISION: pair now? Type Y to pair, or N to skip"
  if ($p -match "^[Yy]") {
    & $node (Join-Path $App "filer\agent.mjs") pair --home $Home_
    & (Join-Path $App "filer\windows\stop.ps1") -Quiet
    & (Join-Path $App "filer\windows\start.ps1")
  }
}

# 7. tidy up: the installer itself isn't needed any more (asks first)
$kit = Split-Path -Parent $Src                       # the "FLOWSMITH Filer" folder that came out of the zip
$outer = Split-Path -Parent $kit                     # Windows' "Extract All" folder ("FLOWSMITH-Filer")
if ((Test-Path (Join-Path $kit "Install FLOWSMITH Filer.cmd")) -and ((Split-Path -Leaf $kit) -eq "FLOWSMITH Filer")) {
  Head "7. Tidy up"
  $t = Read-Host "Remove the installer folder and its zip from your computer now? Type Y (recommended) or N"
  if ($t -match "^[Yy]") {
    $targets = @("`"$kit`"")
    if ((Split-Path -Leaf $outer) -like "FLOWSMITH-Filer*" -and @(Get-ChildItem -LiteralPath $outer -Force).Count -eq 1) { $targets = @("`"$outer`"") }
    $zips = @(Get-ChildItem -LiteralPath (Split-Path -Parent $outer) -Filter "FLOWSMITH-Filer*.zip" -File -ErrorAction SilentlyContinue) + @(Get-ChildItem -LiteralPath $outer -Filter "FLOWSMITH-Filer*.zip" -File -ErrorAction SilentlyContinue)
    $del = ($zips | ForEach-Object { "del /q `"$($_.FullName)`"" }) -join " & "
    $cmdline = "/c timeout /t 5 /nobreak >nul & rmdir /s /q $($targets[0])" + $(if ($del) { " & $del" } else { "" })
    Start-Process -WindowStyle Hidden -FilePath "cmd.exe" -ArgumentList $cmdline -WorkingDirectory $env:USERPROFILE
    Say "The installer folder and zip will be gone a few seconds after you close this window."
  }
}

Head "Done"
Say "The filer is running. New Flow Music downloads land in Desktop > Flow Music Albums > album > song > Review."
Say "Album zips (Album 1 - ....zip) and album packs (.md) in Downloads are read and filed by themselves."
Say "Keep or dispose songs on the FLOWSMITH Dashboard (Start menu > FLOWSMITH Dashboard)."
Say "To stop it: Start menu > Run > powershell -File `"$App\filer\windows\stop.ps1`""
