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

swiftc -O -swift-version 5 main.swift \
  -o "$APP/Contents/MacOS/DoYouRadio" \
  -framework AppKit -framework AVFoundation -framework MediaPlayer

codesign --force --sign - "$APP"

echo "Installing to ~/Applications..."
mkdir -p "$HOME/Applications"
pkill -x DoYouRadio 2>/dev/null || true
rm -rf "$HOME/Applications/$APP"
cp -R "$APP" "$HOME/Applications/"

open "$HOME/Applications/$APP"
echo "Done. Look for the radio icon in your menu bar."
