#!/bin/zsh
# Builds Lapa.app and a drag-to-Applications DMG into dist/.
# Usage: scripts/make-release.sh [version]
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:-1.0}"
DIST=dist
APP="$DIST/Lapa.app"

echo "→ Derleniyor (Apple Silicon + Intel)…"
if swift build -c release --arch arm64 --arch x86_64 >/dev/null 2>&1; then
  BIN=".build/apple/Products/Release/Lapa"
else
  echo "  (evrensel derleme olmadı, sadece bu Mac'in mimarisi)"
  swift build -c release >/dev/null
  BIN=".build/release/Lapa"
fi

rm -rf "$DIST"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Lapa"

echo "→ Simge…"
ICONSET="$DIST/AppIcon.iconset"
mkdir -p "$ICONSET"
"$BIN" --render-icon "$DIST/icon-1024.png"
for s in 16 32 128 256 512; do
  sips -z $s $s "$DIST/icon-1024.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  d=$((s * 2))
  sips -z $d $d "$DIST/icon-1024.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Lapa</string>
  <key>CFBundleDisplayName</key><string>Lapa</string>
  <key>CFBundleIdentifier</key><string>app.lapa.desktop</string>
  <key>CFBundleExecutable</key><string>Lapa</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${VERSION}</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

echo "→ İmza (yerel)…"
codesign --force --deep --sign - "$APP"

echo "→ DMG…"
ROOT="$DIST/dmg"
mkdir -p "$ROOT"
cp -R "$APP" "$ROOT/"
ln -s /Applications "$ROOT/Applications"
hdiutil create -volname "Lapa" -srcfolder "$ROOT" -ov -format UDZO "$DIST/Lapa-$VERSION.dmg" >/dev/null
rm -rf "$ROOT"
echo "✓ $DIST/Lapa-$VERSION.dmg"
