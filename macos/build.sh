#!/bin/sh
# Builds Pastey.app (a menu bar app) into macos/build/. Needs Xcode or the
# Command Line Tools (xcode-select --install). Run from anywhere.
set -e
cd "$(dirname "$0")"
swift build -c release --arch arm64 --arch x86_64
BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/Pastey"
APP=build/Pastey.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/Pastey"
cp Info.plist "$APP/Contents/Info.plist"
# App icon (shown on notifications) made from AppIcon.png.
ICONSET=build/AppIcon.iconset
rm -rf "$ICONSET"; mkdir -p "$ICONSET" "$APP/Contents/Resources"
for s in 16 32 128 256 512; do
  sips -z $s $s AppIcon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) AppIcon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
# Ad-hoc signature so notifications and Keychain work on your own Mac.
codesign --force --deep --sign - "$APP"
echo "Built $PWD/$APP"
echo "Copy it to /Applications and open it. First time: right-click > Open."
