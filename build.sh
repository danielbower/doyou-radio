#!/bin/bash
# Builds "DoYou Radio.app", installs it in ~/Applications and opens it.
#   bash build.sh            build, install and open
#   bash build.sh --release  build and zip it into dist/ for a GitHub release, without installing
set -e
cd "$(dirname "$0")"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "Swift isn't installed yet. Run this, accept the prompt, then run build.sh again:"
  echo "  xcode-select --install"
  exit 1
fi

APP="DoYou Radio.app"
RELEASE=false
[ "$1" = "--release" ] && RELEASE=true
# The oldest macOS it runs on; keep in step with LSMinimumSystemVersion in Info.plist.
MIN_MACOS=12.0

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

# Build for Apple Silicon and Intel Macs, then join them into one app.
BUILD_WORK="$(mktemp -d)"
for ARCH in arm64 x86_64; do
  swiftc -O -swift-version 5 main.swift \
    -target "$ARCH-apple-macos$MIN_MACOS" \
    -o "$BUILD_WORK/DoYouRadio-$ARCH" \
    -framework AppKit -framework AVFoundation -framework MediaPlayer
done
lipo -create "$BUILD_WORK"/DoYouRadio-* -output "$APP/Contents/MacOS/DoYouRadio"
rm -rf "$BUILD_WORK"

codesign --force --sign - "$APP"

if $RELEASE; then
  VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)"
  mkdir -p dist
  ZIP="dist/DoYou-Radio-$VERSION.zip"
  rm -f "$ZIP"
  ditto -c -k --keepParent "$APP" "$ZIP"   # ditto keeps the app's signature intact
  echo "Done. Release zip: $ZIP"
  exit 0
fi

echo "Installing to ~/Applications..."
mkdir -p "$HOME/Applications"
pkill -x DoYouRadio 2>/dev/null || true
rm -rf "$HOME/Applications/$APP"
cp -R "$APP" "$HOME/Applications/"
touch "$HOME/Applications/$APP"   # nudge Finder to pick up a changed icon

open "$HOME/Applications/$APP"
echo "Done. Look for the banana in your menu bar."
