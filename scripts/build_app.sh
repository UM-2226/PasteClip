#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

echo "Building PasteClip (release)..."
swift build -c release

BIN_PATH="$ROOT_DIR/.build/release/PasteClip"
APP_DIR="$ROOT_DIR/build/PasteClip.app"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/PasteClip"
cp "$ROOT_DIR/Assets/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
cp "$ROOT_DIR/Assets/Paste/Copy.aiff" "$APP_DIR/Contents/Resources/Copy.aiff"
cp "$ROOT_DIR/Assets/Paste/Paste.aiff" "$APP_DIR/Contents/Resources/Paste.aiff"
cp "$ROOT_DIR/Assets/Paste/paste_statusbar.png" "$APP_DIR/Contents/Resources/paste_statusbar.png"
cp "$ROOT_DIR/Assets/Paste/paste_statusbar@2x.png" "$APP_DIR/Contents/Resources/paste_statusbar@2x.png"
cp "$ROOT_DIR/Assets/CopyClip/copyclip_statusbar.png" "$APP_DIR/Contents/Resources/copyclip_statusbar.png"
cp "$ROOT_DIR/Assets/CopyClip/copyclip_statusbar@2x.png" "$APP_DIR/Contents/Resources/copyclip_statusbar@2x.png"

cat > "$APP_DIR/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>PasteClip</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.local.PasteClip</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>PasteClip</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP_DIR"
echo "Built and signed: $APP_DIR"
