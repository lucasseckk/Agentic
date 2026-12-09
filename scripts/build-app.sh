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
# Release (scripts/release.sh): AGENTIC_SIGN_IDENTITY nennt die Developer-ID; signiert wird mit
# Hardened Runtime, Zeitstempel und Resources/Agentic.entitlements. Mit „-“ entsteht ein ad hoc
# signierter, gehärteter Build zum lokalen Ausprobieren.
# Sonst bleibt die Signatur mit der lokalen Identität (scripts/setup-signing.sh) über Neubauten
# gleich, sodass macOS erteilte Freigaben behält; ohne sie wird ad hoc signiert.
IDENTITY="Agentic Local Signing"
if [[ -n "${AGENTIC_SIGN_IDENTITY:-}" ]]; then
    HARDENED=(--force --options runtime --sign "$AGENTIC_SIGN_IDENTITY")
    [[ "$AGENTIC_SIGN_IDENTITY" != "-" ]] && HARDENED+=(--timestamp)
    codesign "${HARDENED[@]}" "$APP/Contents/MacOS/agentic-bridge"
    codesign "${HARDENED[@]}" --entitlements Resources/Agentic.entitlements "$APP"
elif security find-certificate -c "$IDENTITY" >/dev/null 2>&1; then
    codesign --force --sign "$IDENTITY" "$APP/Contents/MacOS/agentic-bridge" >/dev/null
    codesign --force --sign "$IDENTITY" "$APP" >/dev/null
else
    codesign --force --sign - "$APP" >/dev/null
fi

echo "$APP"
