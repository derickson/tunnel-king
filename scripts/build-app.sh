#!/bin/zsh
# Builds build/Tunnel King.app using only SwiftPM + the Command Line Tools (no Xcode).
set -euo pipefail
cd "$(dirname "$0")/.."
# SwiftUI's @State macro plugin ships with Xcode.app, not the Command Line Tools.
# We keep using the CLT compiler and just point it at that plugin folder
# (no IDE, no sudo, no xcode-select change). If Xcode is absent, this is a no-op.
PLUGINS=/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/usr/lib/swift/host/plugins
FLAGS=()
[ -d "$PLUGINS" ] && FLAGS=(-Xswiftc -plugin-path -Xswiftc "$PLUGINS")
swift build -c release "${FLAGS[@]}"
BIN=$(swift build -c release "${FLAGS[@]}" --show-bin-path)/TunnelKing
APP="build/Tunnel King.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/TunnelKing"
[ -f scripts/AppIcon.icns ] && cp scripts/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Tunnel King</string>
  <key>CFBundleDisplayName</key><string>Tunnel King</string>
  <key>CFBundleIdentifier</key><string>com.local.tunnelking</string>
  <key>CFBundleExecutable</key><string>TunnelKing</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
echo "Built: $APP"
