#!/usr/bin/env bash
# Legt einmalig die lokale Signatur-Identität „Agentic Local Signing“ im Anmelde-Schlüsselbund an.
# build-app.sh signiert damit statt ad hoc; so bleibt die Signatur über Neubauten gleich und
# macOS fragt Freigaben wie den Kalenderzugriff nicht nach jedem Build erneut ab.
set -euo pipefail

NAME="Agentic Local Signing"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-certificate -c "$NAME" "$KEYCHAIN" >/dev/null 2>&1; then
    echo "„$NAME“ ist bereits eingerichtet."
    exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat >"$TMP/cert.cnf" <<CNF
[req]
distinguished_name = dn
prompt = no
x509_extensions = ext
[dn]
CN = $NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CNF

openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$TMP/cert.cnf" \
    -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2>/dev/null
# Das Passwort schützt nur die temporäre Datei für den Import.
openssl pkcs12 -export -legacy -inkey "$TMP/key.pem" -in "$TMP/cert.pem" \
    -out "$TMP/identity.p12" -passout pass:agentic 2>/dev/null
security import "$TMP/identity.p12" -k "$KEYCHAIN" -P agentic -T /usr/bin/codesign >/dev/null

echo "„$NAME“ angelegt. Beim ersten Build fragt macOS evtl., ob codesign den Schlüssel nutzen darf: „Immer erlauben“."
