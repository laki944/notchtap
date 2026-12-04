#!/bin/zsh
# Builds build/NotchTap.app from the Swift package, no Xcode project needed.
#
#   ./build.sh            build + sign
#   ./build.sh dmg        + build/NotchTap-<verzija>.dmg (with an Applications shortcut)
#
# Signing (first one available):
#   1. SIGN_ID="Developer ID Application: Name (TEAMID)" ./build.sh dmg   ← with a paid Apple developer account
#   2. "NotchTap Self-Signed" from the keychain                          ← create it with ./make-cert.sh
#   3. ad-hoc (identity changes with every build)
#
# Notarization (Developer ID only):
#   xcrun notarytool store-credentials notchtap --apple-id … --team-id …   (once)
#   SIGN_ID="Developer ID Application: …" NOTARY_PROFILE=notchtap ./build.sh dmg
set -e
cd "$(dirname "$0")"

VERSION=${VERSION:-0.3.1}
BUILD_NUMBER=${BUILD_NUMBER:-$(date +%Y%m%d%H%M)}
BUNDLE_ID=local.notchtap
APP=build/NotchTap.app

echo "▸ Compiling (release)…"
swift build -c release
BIN="$(swift build -c release --show-bin-path)/NotchTap"

echo "▸ Building $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/NotchTap"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>NotchTap</string>
  <key>CFBundleDisplayName</key><string>NotchTap</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleExecutable</key><string>NotchTap</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSUserNotificationAlertStyle</key><string>alert</string>
</dict>
</plist>
PLIST

# Icon: if Resources/AppIcon.png (1024×1024) exists, build an .icns
if [[ -f Resources/AppIcon.png ]]; then
  ICONSET=build/AppIcon.iconset
  rm -rf "$ICONSET"; mkdir -p "$ICONSET"
  for s in 16 32 128 256 512; do
    sips -z $s $s Resources/AppIcon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) Resources/AppIcon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
  /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APP/Contents/Info.plist"
fi

# Signing
IDENTITY="${SIGN_ID:-}"
if [[ -z "$IDENTITY" ]] && security find-identity -p codesigning 2>/dev/null | grep -q "NotchTap Self-Signed"; then
  IDENTITY="NotchTap Self-Signed"
fi
if [[ -n "$IDENTITY" ]]; then
  echo "▸ Signing: $IDENTITY"
  if [[ "$IDENTITY" == Developer\ ID* ]]; then
    codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP"
  else
    codesign --force --options runtime --timestamp=none --sign "$IDENTITY" "$APP"
  fi
else
  echo "▸ Signing ad-hoc (run ./make-cert.sh for a stable signature)"
  codesign --force --sign - "$APP"
fi
codesign --verify --strict "$APP"

if [[ "$1" == "dmg" ]]; then
  DMG="build/NotchTap-$VERSION.dmg"
  STAGE=build/dmg
  echo "▸ Building $DMG"
  rm -rf "$STAGE" "$DMG"; mkdir -p "$STAGE"
  cp -R "$APP" "$STAGE/"
  ln -s /Applications "$STAGE/Applications"
  hdiutil create -volname "NotchTap" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
  rm -rf "$STAGE"
  [[ -n "$IDENTITY" ]] && codesign --force --sign "$IDENTITY" "$DMG"

  if [[ -n "$NOTARY_PROFILE" ]]; then
    echo "▸ Notarizing…"
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
  fi
  echo "✓ $DMG"
fi

echo "✓ $APP (version $VERSION, build $BUILD_NUMBER)"
