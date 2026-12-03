#!/bin/bash
# Builds "DoYou Radio.app", installs it in ~/Applications and opens it.
set -e
cd "$(dirname "$0")"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "Swift isn't installed yet. Run this, accept the prompt, then run build.sh again:"
  echo "  xcode-select --install"
  exit 1
fi

APP="DoYou Radio.app"

echo "Building..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"

# Draw the app icon and turn it into AppIcon.icns.
ICON_WORK="$(mktemp -d)"
swiftc -O makeicon.swift -o "$ICON_WORK/makeicon"
"$ICON_WORK/makeicon" "$ICON_WORK/AppIcon.iconset"
iconutil -c icns "$ICON_WORK/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICON_WORK"

swiftc -O -swift-version 5 main.swift \
  -o "$APP/Contents/MacOS/DoYouRadio" \
  -framework AppKit -framework AVFoundation -framework MediaPlayer

codesign --force --sign - "$APP"

echo "Installing to ~/Applications..."
mkdir -p "$HOME/Applications"
pkill -x DoYouRadio 2>/dev/null || true
rm -rf "$HOME/Applications/$APP"
cp -R "$APP" "$HOME/Applications/"
touch "$HOME/Applications/$APP"   # nudge Finder to pick up a changed icon

open "$HOME/Applications/$APP"
echo "Done. Look for the banana in your menu bar."
