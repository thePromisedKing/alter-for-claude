#!/bin/sh
# Builds "Alter.app" (Apple Silicon + Intel) and dist/Alter.dmg.
# Usage: ./build.sh [install|release]
#   install   also copies the app to ~/Applications
#   release   signs with a Developer ID and notarizes the DMG. Needs that certificate and,
#             once: xcrun notarytool store-credentials alter
set -e
cd "$(dirname "$0")"
APP="build/Alter.app"
rm -rf build dist
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" dist build/AppIcon.iconset
swift icon.swift build/icon.png
for s in 16 32 128 256 512; do
  sips -z $s $s build/icon.png --out build/AppIcon.iconset/icon_${s}x${s}.png >/dev/null
  sips -z $((s*2)) $((s*2)) build/icon.png --out build/AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
for arch in arm64 x86_64; do
  swiftc -O -parse-as-library -target $arch-apple-macos13 main.swift -o build/Alter-$arch
done
lipo -create build/Alter-arm64 build/Alter-x86_64 -output "$APP/Contents/MacOS/Alter"
cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Alter</string>
  <key>CFBundleIdentifier</key><string>io.github.thepromisedking.alter</string>
  <key>CFBundleExecutable</key><string>Alter</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0.0</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
EOF
if [ "$1" = release ]; then
  codesign --force --options runtime --timestamp --sign "Developer ID Application" "$APP"
else
  codesign --force --sign - "$APP"  # ad-hoc: fine on this Mac, blocked by Gatekeeper on others
fi

mkdir build/dmg
cp -R "$APP" build/dmg/
ln -s /Applications build/dmg/Applications
hdiutil create -quiet -volname "Alter" -srcfolder build/dmg -ov -format UDZO dist/Alter.dmg
if [ "$1" = release ]; then
  codesign --timestamp --sign "Developer ID Application" dist/Alter.dmg
  xcrun notarytool submit dist/Alter.dmg --keychain-profile alter --wait
  xcrun stapler staple dist/Alter.dmg  # fails if Apple rejected the DMG
  spctl -a -vv -t open --context context:primary-signature dist/Alter.dmg
fi
echo "Built dist/Alter.dmg"

if [ "$1" = install ]; then
  pkill -x Alter || true
  rm -rf "$HOME/Applications/Alter.app"
  cp -R "$APP" "$HOME/Applications/"
  echo "Installed to ~/Applications/Alter.app"
fi
