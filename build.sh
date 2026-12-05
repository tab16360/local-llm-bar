#!/bin/zsh
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="${APP_DIR:-$HOME/Applications}"
APP_NAME="${APP_NAME:-本地大模型状态栏.app}"
APP="$APP_DIR/$APP_NAME"

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleExecutable</key>
    <string>LocalLLMBar</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>io.github.localllmbar.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>LocalLLMBar</string>
    <key>CFBundleDisplayName</key>
    <string>LocalLLMBar</string>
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
</dict>
</plist>
PLIST

if [[ -f "$SCRIPT_DIR/assets/AppIcon.icns" ]]; then
  cp "$SCRIPT_DIR/assets/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

echo "Compiling Sources/LocalLLMBar.swift..."
swiftc -O \
  -framework AppKit \
  -framework SwiftUI \
  -framework Combine \
  -framework IOKit \
  "$SCRIPT_DIR/Sources/LocalLLMBar.swift" \
  -o "$APP/Contents/MacOS/LocalLLMBar"

codesign --force --deep --sign - "$APP"
echo "Built: $APP"

if [[ "${1:-}" == "--run" ]]; then
  pkill -x LocalLLMBar 2>/dev/null || true
  open "$APP"
  echo "Launched: $APP"
fi
