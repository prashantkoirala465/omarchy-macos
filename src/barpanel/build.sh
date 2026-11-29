#!/bin/zsh
# Builds ~/Applications/BarPanel.app (native SwiftUI panels for the SketchyBar top bar)
set -e
cd "${0:A:h}"
APP="$HOME/Applications/BarPanel.app"
mkdir -p build "$APP/Contents/MacOS"
clang -fobjc-arc -O2 -mmacosx-version-min=14.0 -c Sources/NightShift.m -o build/NightShift.o
swiftc -O -target arm64-apple-macos14 -import-objc-header Sources/Bridge.h \
  Sources/*.swift build/NightShift.o -o "$APP/Contents/MacOS/barpanel" \
  -framework AppKit -framework SwiftUI -framework CoreAudio -framework AudioToolbox \
  -framework CoreWLAN -framework IOBluetooth -framework IOKit -framework CoreLocation
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.barpanel</string>
  <key>CFBundleName</key><string>BarPanel</string>
  <key>CFBundleExecutable</key><string>barpanel</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSLocationUsageDescription</key><string>Used for the weather panel and to show Wi-Fi network names.</string>
  <key>NSLocationWhenInUseUsageDescription</key><string>Used for the weather panel and to show Wi-Fi network names.</string>
  <key>NSBluetoothAlwaysUsageDescription</key><string>Used by the Bluetooth panel to list and connect devices.</string>
  <key>NSAppleEventsUsageDescription</key><string>Used to switch light/dark mode, for restart/shut down, and to show and control what Music or Spotify is playing.</string>
</dict></plist>
PLIST
codesign --force --sign - "$APP" >/dev/null 2>&1
mkdir -p "$HOME/.local/bin"
ln -sf "$APP/Contents/MacOS/barpanel" "$HOME/.local/bin/barpanel"
echo "built $APP"
clang -O2 -framework CoreFoundation "$(dirname "$0")/ctl/bp.c" -o "$HOME/.local/bin/bp"
