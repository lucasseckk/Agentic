#!/usr/bin/env bash
# Baut build/Agentic.app aus dem Swift Package (Standard: release, alternativ: debug).
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
swift build -c "$CONFIG" --product Agentic
BIN="$(swift build -c "$CONFIG" --show-bin-path)/Agentic"

APP="build/Agentic.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/Agentic"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP" >/dev/null

echo "$APP"
