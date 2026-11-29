#!/bin/zsh
# Builds ~/Applications/Motion.app (Hyprland-style window animations drawn over Rift's instant tiling)
set -e
cd "${0:A:h}"
APP="$HOME/Applications/Motion.app"
mkdir -p "$APP/Contents/MacOS"
swiftc -O -target arm64-apple-macos14 Sources/*.swift -o "$APP/Contents/MacOS/motion" \
  -framework AppKit -framework QuartzCore -framework ScreenCaptureKit
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.motion</string>
  <key>CFBundleName</key><string>Motion</string>
  <key>CFBundleExecutable</key><string>motion</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
# A fixed designated requirement, so the Screen Recording permission survives rebuilds.
codesign --force --sign - -r='designated => identifier "local.motion"' "$APP" >/dev/null 2>&1
echo "built $APP"
