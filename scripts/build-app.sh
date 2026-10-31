#!/usr/bin/env bash
# Baut build/Agentic.app samt agentic-bridge (Standard: release, alternativ: debug).
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
swift build -c "$CONFIG" --product Agentic
swift build -c "$CONFIG" --product agentic-bridge
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

APP="build/Agentic.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN_DIR/Agentic" "$BIN_DIR/agentic-bridge" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP" >/dev/null

echo "$APP"
