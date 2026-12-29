#!/bin/zsh
# Builds build/Stiff.app.
set -euo pipefail
cd "${0:A:h}"
swift build -c release --product Stiff
app=build/Stiff.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/Stiff" "$app/Contents/MacOS/Stiff"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>local.stiff</string>
    <key>CFBundleName</key><string>Stiff</string>
    <key>CFBundleExecutable</key><string>Stiff</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$app"
# macOS ties the Accessibility approval to this exact build. Clear the old one, or Settings
# shows Stiff as allowed while macOS keeps asking.
tccutil reset Accessibility local.stiff || true
echo "Built $PWD/$app"
