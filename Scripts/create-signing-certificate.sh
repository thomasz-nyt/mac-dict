#!/bin/bash
# Run once. Creates a local code-signing certificate in your login keychain, so that macOS keeps
# MacDict's Accessibility permission across rebuilds.
set -euo pipefail

NAME="MacDict Local Signing"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Not "grep -q": quitting early would fail the pipeline under pipefail.
if security find-identity -p codesigning "$KEYCHAIN" | grep -F "$NAME" >/dev/null; then
    echo "\"$NAME\" already exists, so nothing changed."
    exit 0
fi
# Protects the key only while it moves from this temporary folder into the keychain.
PASSPHRASE="$(uuidgen)"
# The system LibreSSL writes a PKCS#12 file that `security` can read.
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=$NAME" \
    -addext "basicConstraints=critical,CA:false" \
    -addext "keyUsage=critical,digitalSignature" \
    -addext "extendedKeyUsage=critical,codeSigning" \
    -keyout "$WORK/key.pem" -out "$WORK/certificate.pem" 2>/dev/null
/usr/bin/openssl pkcs12 -export -name "$NAME" -inkey "$WORK/key.pem" -in "$WORK/certificate.pem" \
    -out "$WORK/identity.p12" -passout "pass:$PASSPHRASE"
security import "$WORK/identity.p12" -k "$KEYCHAIN" -P "$PASSPHRASE" -T /usr/bin/codesign

cp /usr/bin/true "$WORK/signing-test"
codesign --force --sign "$NAME" "$WORK/signing-test"
echo "Signing works."

# The old entry belongs to the anonymous signature and would never match again.
tccutil reset Accessibility com.thomasznyt.macdict || true
echo "Now run Scripts/build-app.sh, open the app and allow Accessibility one last time."
