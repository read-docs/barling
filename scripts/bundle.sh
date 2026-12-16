#!/usr/bin/env bash
# Builds MenuBarPet.app (menu bar only, no Dock icon) into ./build.
#
#   scripts/bundle.sh             build ./build/MenuBarPet.app
#   scripts/bundle.sh --install   ...and copy it to ~/Applications, then launch it
set -euo pipefail

cd "$(dirname "$0")/.."
APP_NAME="MenuBarPet"
BUNDLE_ID="app.menubarpet.MenuBarPet"
VERSION="1.0.0"
OUT="build/${APP_NAME}.app"
INSTALL=0
[[ "${1:-}" == "--install" ]] && INSTALL=1

echo "==> Building release binary"
swift build -c release --product "$APP_NAME"
BIN="$(swift build -c release --show-bin-path)/$APP_NAME"

echo "==> Assembling $OUT"
rm -rf "$OUT"
mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"
cp "$BIN" "$OUT/Contents/MacOS/$APP_NAME"

cat > "$OUT/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>               <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>        <string>Menu Bar Pet</string>
    <key>CFBundleIdentifier</key>         <string>${BUNDLE_ID}</string>
    <key>CFBundleExecutable</key>         <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>           <string>AppIcon</string>
    <key>CFBundlePackageType</key>        <string>APPL</string>
    <key>CFBundleShortVersionString</key> <string>${VERSION}</string>
    <key>CFBundleVersion</key>            <string>1</string>
    <key>LSMinimumSystemVersion</key>     <string>13.0</string>
    <key>LSUIElement</key>                <true/>
    <key>NSHighResolutionCapable</key>    <true/>
</dict>
</plist>
PLIST

echo "==> Rendering app icon"
ICONSET="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$ICONSET"
"$BIN" --icon "$ICONSET/source.png"
for size in 16 32 128 256 512; do
    sips -z $size $size "$ICONSET/source.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    sips -z $((size * 2)) $((size * 2)) "$ICONSET/source.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
rm "$ICONSET/source.png"
iconutil -c icns "$ICONSET" -o "$OUT/Contents/Resources/AppIcon.icns"

echo "==> Signing (ad hoc)"
codesign --force --deep --sign - "$OUT" >/dev/null

echo "Built $OUT"

if [[ $INSTALL == 1 ]]; then
    DEST="$HOME/Applications"
    mkdir -p "$DEST"
    pkill -x "$APP_NAME" 2>/dev/null || true
    rm -rf "$DEST/${APP_NAME}.app"
    cp -R "$OUT" "$DEST/"
    echo "Installed to $DEST/${APP_NAME}.app"
    open "$DEST/${APP_NAME}.app"
fi
