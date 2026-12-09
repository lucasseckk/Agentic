#!/usr/bin/env bash
# Baut ein veröffentlichbares Agentic.app: Developer-ID-Signatur mit Hardened Runtime,
# Notarisierung, Staple und Prüfung. Ergebnis: build/Agentic-<Version>.zip samt SHA-256.
# Einmalige Einrichtung: docs/release.md, Abschnitt „Release-Build“.
#   AGENTIC_SIGN_IDENTITY   "Developer ID Application: Name (TEAMID)"
#   AGENTIC_NOTARY_PROFILE  Profil aus `xcrun notarytool store-credentials`
set -euo pipefail
cd "$(dirname "$0")/.."

: "${AGENTIC_SIGN_IDENTITY:?AGENTIC_SIGN_IDENTITY fehlt (Developer ID Application: …)}"
: "${AGENTIC_NOTARY_PROFILE:?AGENTIC_NOTARY_PROFILE fehlt (xcrun notarytool store-credentials …)}"
if [[ "$AGENTIC_SIGN_IDENTITY" != "Developer ID Application:"* ]]; then
    echo "Release-Builds brauchen ein „Developer ID Application“-Zertifikat." >&2
    exit 1
fi

APP="build/Agentic.app"
./scripts/build-app.sh release >/dev/null
VERSION="$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")"
ZIP="build/Agentic-$VERSION.zip"

echo "Signatur prüfen …"
codesign --verify --strict --verbose=2 "$APP/Contents/MacOS/agentic-bridge"
codesign --verify --strict --verbose=2 "$APP"
for binary in "$APP" "$APP/Contents/MacOS/agentic-bridge"; do
    if ! codesign --display --verbose=2 "$binary" 2>&1 | grep -q "flags=.*runtime"; then
        echo "Hardened Runtime fehlt: $binary" >&2
        exit 1
    fi
done

echo "Notarisieren …"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
RESULT="$(xcrun notarytool submit "$ZIP" --keychain-profile "$AGENTIC_NOTARY_PROFILE" --wait --output-format json)"
STATUS="$(plutil -extract status raw - <<<"$RESULT")"
if [[ "$STATUS" != "Accepted" ]]; then
    ID="$(plutil -extract id raw - <<<"$RESULT")"
    echo "Notarisierung: $STATUS" >&2
    xcrun notarytool log "$ID" --keychain-profile "$AGENTIC_NOTARY_PROFILE" >&2
    exit 1
fi

echo "Ticket anheften und prüfen …"
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"
spctl --assess --type execute --verbose=2 "$APP"

# Das ZIP neu packen, damit es das angeheftete Ticket enthält.
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
shasum -a 256 "$ZIP"
