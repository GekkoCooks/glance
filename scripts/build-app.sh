#!/usr/bin/env bash
# Builds build/Glance.app. Set GLANCE_SIGN_IDENTITY to a codesigning identity to avoid
# macOS re-asking for Reminders access after every rebuild (ad-hoc signing changes each time).
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product Glance
BIN="$(swift build -c release --show-bin-path)/Glance"
APP="build/Glance.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Glance"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign "${GLANCE_SIGN_IDENTITY:--}" "$APP"
echo "Built $APP"
