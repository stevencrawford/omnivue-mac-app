#!/usr/bin/env bash
# Builds the Omnivue Status Bar .app bundle: resolves the omnivue binary,
# compiles the Swift app in release mode, assembles the bundle (LSUIElement,
# no Dock icon), and ad-hoc code signs it.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Omnivue Status Bar"
BUNDLE_ID="${OMNIVUE_MAC_APP_BUNDLE_ID:-dev.omnivue.statusbar}"
VERSION="${OMNIVUE_MAC_APP_VERSION:-0.1.0}"
BUILD="${OMNIVUE_MAC_APP_BUILD:-1}"

DIST="$REPO_ROOT/dist"
APP="$DIST/$APP_NAME.app"
CONTENTS="$APP/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

cd "$REPO_ROOT"

echo "==> Resolving omnivue binary" >&2
"$REPO_ROOT/scripts/fetch-omnivue-bin.sh"
BIN="$REPO_ROOT/.build/omnivue-bin/omnivue"

echo "==> Building Swift app (release)" >&2
swift build -c release

echo "==> Assembling $APP_NAME.app" >&2
rm -rf "$APP"
mkdir -p "$MACOS" "$RESOURCES"
cp "$REPO_ROOT/.build/release/OmnivueStatusBar" "$MACOS/OmnivueStatusBar"
cp "$BIN" "$RESOURCES/omnivue"
chmod +x "$RESOURCES/omnivue"
if [[ -f "$REPO_ROOT/Resources/AppIcon.icns" ]]; then
  cp "$REPO_ROOT/Resources/AppIcon.icns" "$RESOURCES/AppIcon.icns"
fi
if [[ -f "$REPO_ROOT/Resources/StatusBarIcon.png" ]]; then
  cp "$REPO_ROOT/Resources/StatusBarIcon.png" "$RESOURCES/StatusBarIcon.png"
fi

cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>OmnivueStatusBar</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$BUILD</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.developer-tools</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright (c) 2026 Steven Crawford</string>
</dict>
</plist>
PLIST

echo "==> Code signing (ad hoc)" >&2
codesign --force --deep --sign - "$APP"

echo "Built: $APP"
