#!/usr/bin/env bash
# Baut Agentic (release) und installiert es nach /Applications/Agentic.app.
# Eine laufende installierte Instanz wird beendet und danach neu gestartet.
set -euo pipefail
cd "$(dirname "$0")/.."

TARGET="/Applications/Agentic.app"
EXECUTABLE="$TARGET/Contents/MacOS/Agentic"

./scripts/build-app.sh release

if pgrep -f "$EXECUTABLE" >/dev/null; then
    pkill -f "$EXECUTABLE"
    for _ in $(seq 50); do
        pgrep -f "$EXECUTABLE" >/dev/null || break
        sleep 0.1
    done
fi

rm -rf "$TARGET"
ditto build/Agentic.app "$TARGET"
open "$TARGET"

echo "Installiert: $TARGET ($(git rev-parse --short HEAD))"
