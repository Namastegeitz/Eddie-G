# Puts a "Cymatic Light Chamber" icon on your Desktop (Windows). Double-click it and the app opens in its own
# window, like an installed app (Edge or Chrome app mode; it falls back to your default browser).
# Safe to run again: it just replaces the icon.
#   irm https://namastegeitz.github.io/Eddie-G/cymatic-light-chamber/files/add-desktop-icon.ps1 | iex
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
$site = "https://namastegeitz.github.io/Eddie-G/cymatic-light-chamber/"
$name = "Cymatic Light Chamber"

# the icon file lives in your user folder, so the shortcut keeps its picture
$appDir = Join-Path $env:LOCALAPPDATA "CymaticLightChamber"
New-Item -ItemType Directory -Force -Path $appDir | Out-Null
$ico = Join-Path $appDir "cymatic-light-chamber.ico"
Invoke-WebRequest -UseBasicParsing -Uri ($site + "files/cymatic-light-chamber.ico") -OutFile $ico

$desktop = [Environment]::GetFolderPath("Desktop")
# Edge first (every Windows 10/11 PC has it), then Chrome
$bases = @(${env:ProgramFiles(x86)}, $env:ProgramFiles, $env:LOCALAPPDATA) | Where-Object { $_ }
$browser = foreach ($rel in @("Microsoft\Edge\Application\msedge.exe", "Google\Chrome\Application\chrome.exe")) {
  foreach ($base in $bases) { $exe = Join-Path $base $rel; if (Test-Path $exe) { $exe } }
}
$browser = $browser | Select-Object -First 1

# remove an older copy of either kind
Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $desktop "$name.lnk"), (Join-Path $desktop "$name.url")

if ($browser) {
  $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path $desktop "$name.lnk"))
  $shortcut.TargetPath = $browser
  $shortcut.Arguments = "--app=$site"
  $shortcut.IconLocation = "$ico,0"
  $shortcut.Description = "Sound shapes water, water shapes light"
  $shortcut.Save()
  Write-Host "Done: '$name' is on your Desktop. It opens the app in its own window."
} else {
  $url = Join-Path $desktop "$name.url"
  Set-Content -Path $url -Encoding ASCII -Value "[InternetShortcut]`r`nURL=$site`r`nIconFile=$ico`r`nIconIndex=0`r`n"
  Write-Host "Done: '$name' is on your Desktop. It opens the app in your browser."
}
