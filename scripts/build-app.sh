#!/usr/bin/env bash
# Baut build/Agentic.app aus dem Swift Package (Standard: release, alternativ: debug).
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
# Build outside the repo: iCloud adds Finder attributes inside Documents, which breaks codesign.
SCRATCH="${AGENTIC_SCRATCH:-$HOME/Library/Caches/Agentic-build/$(basename "$PWD")}"
swift build -c "$CONFIG" --product Agentic --scratch-path "$SCRATCH"
BIN="$(swift build -c "$CONFIG" --scratch-path "$SCRATCH" --show-bin-path)/Agentic"

APP="$SCRATCH/Agentic.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/Agentic"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP" >/dev/null

echo "$APP"
