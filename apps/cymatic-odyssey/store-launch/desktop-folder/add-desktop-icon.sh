#!/usr/bin/env bash
# Puts a "Cymatic Light Chamber" icon on your Desktop (Mac, or Linux). Double-click it and the app opens in its
# own window (Chrome, Edge, Brave or Chromium app mode; otherwise your default browser).
# Safe to run again: it just replaces the icon.
#   curl -fsSL https://namastegeitz.github.io/Eddie-G/cymatic-light-chamber/files/add-desktop-icon.sh | bash
set -euo pipefail
SITE="${SITE:-https://namastegeitz.github.io/Eddie-G/cymatic-light-chamber}"
URL="$SITE/"
NAME="Cymatic Light Chamber"
DESK="${DESKTOP_DIR:-$HOME/Desktop}"
mkdir -p "$DESK"

if [ "$(uname)" = "Darwin" ] || [ "${CLC_FORCE_MAC:-}" = 1 ]; then
  APP="$DESK/$NAME.app"
  rm -rf "$APP"
  mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
  curl -fsSL "$SITE/files/cymatic-light-chamber.icns" -o "$APP/Contents/Resources/AppIcon.icns"
  cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Cymatic Light Chamber</string>
  <key>CFBundleDisplayName</key><string>Cymatic Light Chamber</string>
  <key>CFBundleIdentifier</key><string>com.eddieg.cymaticlightchamber.launcher</string>
  <key>CFBundleExecutable</key><string>launch</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
  cat > "$APP/Contents/MacOS/launch" <<LAUNCH
#!/bin/sh
# opens the Cymatic Light Chamber app in its own window
URL="$URL"
for b in "Google Chrome" "Microsoft Edge" "Brave Browser" "Chromium"; do
  if [ -d "/Applications/\$b.app" ] || [ -d "\$HOME/Applications/\$b.app" ]; then
    exec open -na "\$b" --args --app="\$URL"
  fi
done
exec open "\$URL"
LAUNCH
  chmod +x "$APP/Contents/MacOS/launch"
  touch "$APP"  # tell Finder to pick up the icon
  echo "Done: '$NAME' is on your Desktop. It opens the app in its own window."
else
  ICON="$HOME/.local/share/icons/cymatic-light-chamber.png"
  mkdir -p "$(dirname "$ICON")"
  curl -fsSL "$SITE/icon-512.png" -o "$ICON"
  F="$DESK/cymatic-light-chamber.desktop"
  cat > "$F" <<DESKTOP
[Desktop Entry]
Type=Application
Name=$NAME
Comment=Sound shapes water, water shapes light
Exec=xdg-open $URL
Icon=$ICON
Terminal=false
DESKTOP
  chmod +x "$F"
  echo "Done: '$NAME' is on your Desktop. (Some desktops ask you to right-click it and choose 'Allow Launching' once.)"
fi
