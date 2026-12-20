#!/bin/bash
# FLOWSMITH Filer installer for macOS: for this user only, no administrator rights, no open ports.
# Double-click (first time: right-click > Open, because it was downloaded). Needs Node.js 18+ (nodejs.org).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/app"
HOMEDIR="$HOME/Library/Application Support/FLOWSMITH Filer"
APP="$HOMEDIR/app"
NODE="$(command -v node || true)"
[ -z "$NODE" ] && [ -x /opt/homebrew/bin/node ] && NODE=/opt/homebrew/bin/node
[ -z "$NODE" ] && [ -x /usr/local/bin/node ] && NODE=/usr/local/bin/node
if [ -z "$NODE" ] || [ "$("$NODE" -p 'process.versions.node.split(".")[0]')" -lt 18 ]; then
  echo "The filer needs Node.js 18 or later (free). YOUR DECISION: install the LTS from https://nodejs.org, then run this again."
  open "https://nodejs.org/en/download"; exit 1
fi
mkdir -p "$APP"; cp -R "$SRC/." "$APP/"
"$NODE" "$APP/filer/agent.mjs" setup --home "$HOMEDIR" > /dev/null
PL="$HOME/Library/LaunchAgents/app.flowsmith.filer.plist"
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$PL" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>app.flowsmith.filer</string>
  <key>ProgramArguments</key><array><string>$NODE</string><string>$APP/filer/agent.mjs</string><string>run</string><string>--home</string><string>$HOMEDIR</string></array>
  <key>RunAtLoad</key><true/><key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>$HOMEDIR/filer.log</string><key>StandardErrorPath</key><string>$HOMEDIR/filer-errors.log</string>
</dict></plist>
PLIST
launchctl unload "$PL" 2>/dev/null || true
launchctl load "$PL"
URL="$("$NODE" "$APP/filer/agent.mjs" setup --home "$HOMEDIR" | "$NODE" -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>console.log(JSON.parse(s).dashboard))')"
echo "macOS will ask once whether node may use your Downloads and Desktop folders: click Allow (the filer needs both)."
sleep 2; open "$URL"
if "$NODE" -e 'process.exit(require(process.argv[1]).relay?.deviceId ? 0 : 1)' "$HOMEDIR/config.json" 2>/dev/null; then
  echo "Already paired: kept."
else
  read -p "YOUR DECISION: pair this Mac so Claude sessions can send songs from anywhere? (y/N) " P
  if [[ "$P" =~ ^[Yy] ]]; then "$NODE" "$APP/filer/agent.mjs" pair --home "$HOMEDIR"; launchctl unload "$PL"; launchctl load "$PL"; fi
fi
echo "Dashboard: $URL (bookmark it; nothing is added to your Desktop)."
echo "Done. New Flow Music downloads land in Desktop > Flow Music Albums > album > song > Review."
echo "Album zips and album packs (.md) in Downloads are read and filed by themselves. You can delete this installer now."
