#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP=AppSigner.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -target arm64-apple-macos11.0 -O main.swift -o "$APP/Contents/MacOS/AppSigner"
cp Info.plist "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
swiftc -target arm64-apple-macos11.0 -O makeicon.swift -o makeicon
./makeicon icon_1024.png
ICONSET=AppSigner.iconset
rm -rf "$ICONSET"; mkdir "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s icon_1024.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  d=$((s*2))
  sips -z $d $d icon_1024.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppSigner.icns"
rm -rf "$ICONSET" makeicon
xattr -cr "$APP"
codesign --force --deep --sign - "$APP"
echo "Built $APP"
