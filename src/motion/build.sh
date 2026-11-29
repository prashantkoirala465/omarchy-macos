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
# Signed with the local identity from make-identity.sh when it exists, so permissions survive
# rebuilds; otherwise ad hoc (tied to this exact binary, so a rebuild asks for permissions again).
ID="omarchy-macos local code signing"
if security find-certificate -c "$ID" >/dev/null 2>&1; then
  codesign --force --sign "$ID" "$APP"
else
  codesign --force --sign - "$APP" >/dev/null 2>&1
fi
echo "built $APP"
