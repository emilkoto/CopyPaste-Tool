#!/bin/bash
# Builds CopyPaste.app for Apple Silicon (arm64).
#   ./build.sh            -> build/CopyPaste.app
#   ./build.sh install    -> also copies it to /Applications and launches it
#   ./build.sh release    -> also creates build/CopyPaste-<version>-arm64.zip
# Signing: uses $CODESIGN_ID if set, otherwise the first "Apple Development" certificate,
# otherwise ad-hoc (macOS will then ask for Accessibility again after every rebuild).
set -euo pipefail
cd "$(dirname "$0")"

APP=build/CopyPaste.app
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Resources/Info.plist)

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

[ -f Resources/AppIcon.icns ] || swift tools/make_icon.swift "$PWD"

echo "→ Compiling CopyPaste $VERSION (arm64)…"
swiftc -O -swift-version 5 \
  -framework AppKit -framework Carbon -framework SwiftUI -framework ServiceManagement \
  -target arm64-apple-macos14.0 \
  -o "$APP/Contents/MacOS/CopyPaste" Sources/*.swift

cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

ID="${CODESIGN_ID:-$(security find-identity -v -p codesigning 2>/dev/null | grep -m1 '"Apple Development' | awk '{print $2}' || true)}"
echo "→ Signing with: ${ID:-ad-hoc}"
codesign --force --sign "${ID:--}" "$APP"
echo "✓ Built $APP"

case "${1:-}" in
  install)
    pkill -x CopyPaste 2>/dev/null || true
    sleep 0.5
    rm -rf /Applications/CopyPaste.app
    cp -R "$APP" /Applications/
    open /Applications/CopyPaste.app
    echo "✓ Installed to /Applications and launched"
    ;;
  release)
    ZIP="build/CopyPaste-$VERSION-arm64.zip"
    rm -f "$ZIP"
    ditto -c -k --keepParent "$APP" "$ZIP"
    echo "✓ Release archive: $ZIP"
    ;;
esac
