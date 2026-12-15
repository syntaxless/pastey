#!/bin/sh
# Builds a signed Pastey for distribution. Needs a Mac with Xcode (or Command Line Tools).
#
#   ./release.sh appstore      Mac App Store package  -> build/Pastey.pkg  (upload with Transporter)
#   ./release.sh developerid   notarized app + zip     -> build/Pastey-notarized.zip
#
# Settings come from environment variables, see APP_STORE.md for where to find each value:
#   TEAM_ID         10-character Apple Developer team id
#   BUILD_NUMBER    optional, must go up with every upload (default: date+time)
#   appstore:    PROFILE      path to the downloaded Mac App Store provisioning profile
#                APP_CERT     e.g. "3rd Party Mac Developer Application: Your Name (TEAMID)"
#                             (newer accounts: "Apple Distribution: Your Name (TEAMID)")
#                PKG_CERT     e.g. "3rd Party Mac Developer Installer: Your Name (TEAMID)"
#                             (newer accounts: "Mac Installer Distribution: Your Name (TEAMID)")
#   developerid: APP_CERT     e.g. "Developer ID Application: Your Name (TEAMID)"
#                NOTARY_PROFILE  name saved with: xcrun notarytool store-credentials
set -e
MODE="${1:-}"
[ "$MODE" = appstore ] || [ "$MODE" = developerid ] || { sed -n 2,6p "$0"; exit 1; }
: "${TEAM_ID:?set TEAM_ID}" "${APP_CERT:?set APP_CERT}"
cd "$(dirname "$0")"
BUILD_NUMBER="${BUILD_NUMBER:-$(date +%Y%m%d%H%M)}"

swift build -c release --arch arm64 --arch x86_64
BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/Pastey"
APP=build/Pastey.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Pastey"
cp Info.plist "$APP/Contents/Info.plist"
cp PrivacyInfo.xcprivacy "$APP/Contents/Resources/PrivacyInfo.xcprivacy"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"

# Icon. A 1024x1024 AppIcon.png gives the sharpest result (512x512 is scaled up).
ICONSET=build/AppIcon.iconset
rm -rf "$ICONSET"; mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s AppIcon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) AppIcon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

if [ "$MODE" = appstore ]; then
  : "${PROFILE:?set PROFILE}" "${PKG_CERT:?set PKG_CERT}"
  cp "$PROFILE" "$APP/Contents/embedded.provisionprofile"
  ENT=build/AppStore.entitlements
  cp Pastey-AppStore.entitlements "$ENT"
  BID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" Info.plist)
  /usr/libexec/PlistBuddy -c "Add :com.apple.application-identifier string $TEAM_ID.$BID" "$ENT"
  /usr/libexec/PlistBuddy -c "Add :com.apple.developer.team-identifier string $TEAM_ID" "$ENT"
  codesign --force --options runtime --timestamp --entitlements "$ENT" --sign "$APP_CERT" "$APP"
  codesign --verify --strict --verbose=2 "$APP"
  rm -f build/Pastey.pkg
  productbuild --component "$APP" /Applications --sign "$PKG_CERT" build/Pastey.pkg
  echo "Built $PWD/build/Pastey.pkg (build $BUILD_NUMBER). Upload it with the Transporter app."
else
  : "${NOTARY_PROFILE:?set NOTARY_PROFILE}"
  codesign --force --options runtime --timestamp --entitlements Pastey-DeveloperID.entitlements --sign "$APP_CERT" "$APP"
  codesign --verify --strict --verbose=2 "$APP"
  ditto -c -k --keepParent "$APP" build/Pastey-notarize.zip
  xcrun notarytool submit build/Pastey-notarize.zip --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$APP"
  rm -f build/Pastey-notarized.zip
  ditto -c -k --keepParent "$APP" build/Pastey-notarized.zip
  echo "Built $PWD/build/Pastey-notarized.zip (build $BUILD_NUMBER). Opens on any Mac without warnings."
fi
