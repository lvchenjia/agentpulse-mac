#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

echo "Building AgentPulse release binary..."
swift build -c release --disable-sandbox

APP_DIR="dist/AgentPulse.app"
rm -rf "$APP_DIR" dist/AgentPulse-v1.0.zip
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp ".build/release/AgentPulse" "$APP_DIR/Contents/MacOS/AgentPulse"
chmod +x "$APP_DIR/Contents/MacOS/AgentPulse"

cat > "$APP_DIR/Contents/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>AgentPulse</string>
  <key>CFBundleIdentifier</key>
  <string>com.agentpulse.menubar</string>
  <key>CFBundleName</key>
  <string>AgentPulse</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>LSUIElement</key>
  <true/>
</dict>
</plist>
EOF

(cd dist && zip -r -q AgentPulse-v1.0.zip AgentPulse.app)
echo "Packaged: $(pwd)/dist/AgentPulse-v1.0.zip"
ls -lh dist/AgentPulse-v1.0.zip
