# Stops the FLOWSMITH Filer started by start.ps1.
param([switch]$Quiet)
$pidFile = Join-Path (Join-Path $env:LOCALAPPDATA "FLOWSMITH Filer") "filer.pid"
if (Test-Path $pidFile) {
  $id = Get-Content $pidFile -ErrorAction SilentlyContinue
  if ($id) { Stop-Process -Id $id -ErrorAction SilentlyContinue }
  Remove-Item $pidFile -ErrorAction SilentlyContinue
  if (-not $Quiet) { Write-Host "FLOWSMITH Filer stopped." }
} elseif (-not $Quiet) { Write-Host "FLOWSMITH Filer wasn't running." }
