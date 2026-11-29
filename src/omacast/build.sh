#!/bin/zsh
# Builds ~/Applications/OmaCast.app: oma-cast (typecraft-dev/oma-cast, MIT) for macOS.
set -e
cd "${0:A:h}"
APP="$HOME/Applications/OmaCast.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -target arm64-apple-macos14 Sources/*.swift -o "$APP/Contents/MacOS/omacast" \
  -framework AppKit -framework SwiftUI -framework JavaScriptCore -framework Carbon
rsync -a --delete Resources/ "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.omacast</string>
  <key>CFBundleName</key><string>OmaCast</string>
  <key>CFBundleExecutable</key><string>omacast</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Used for Restart, Shut Down, Log Out, Empty Trash and Dark Mode commands.</string>
</dict></plist>
PLIST
codesign --force --sign - "$APP" >/dev/null 2>&1
mkdir -p "$HOME/.local/bin"
ln -sf "$APP/Contents/MacOS/omacast" "$HOME/.local/bin/omacast"
echo "built $APP"
