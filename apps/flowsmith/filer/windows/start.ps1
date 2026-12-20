# Starts the FLOWSMITH Filer hidden (used at sign-in and by the installer). One copy at a time.
$Home_ = Join-Path $env:LOCALAPPDATA "FLOWSMITH Filer"
$App = Join-Path $Home_ "app"
$pidFile = Join-Path $Home_ "filer.pid"
if (Test-Path $pidFile) { $old = Get-Content $pidFile -ErrorAction SilentlyContinue; if ($old -and (Get-Process -Id $old -ErrorAction SilentlyContinue)) { exit 0 } }
$node = (Get-Command node -ErrorAction SilentlyContinue).Source
if (-not $node) { $node = "$env:ProgramFiles\nodejs\node.exe" }
$p = Start-Process -FilePath $node -ArgumentList "`"$App\filer\agent.mjs`"", "run", "--home", "`"$Home_`"" -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $Home_ "filer.log") -RedirectStandardError (Join-Path $Home_ "filer-errors.log")
Set-Content -Path $pidFile -Value $p.Id
