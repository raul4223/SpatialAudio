#!/bin/bash
# Create the self-signed certificate that keeps the app's identity stable
# between versions, so macOS remembers the audio permission. Runs once.
# The private key stays in the login keychain. Never add it to the repository.
set -euo pipefail
name="SpatialAudio Self Signed"
if security find-identity -p codesigning | grep -Fq "\"$name\""; then
    echo "$name já existe."
    exit 0
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
umask 077
/usr/bin/openssl req -x509 -newkey rsa:2048 -sha256 -nodes -days 7300 -subj "/CN=$name" \
    -addext "basicConstraints=critical,CA:false" -addext "keyUsage=critical,digitalSignature" \
    -addext "extendedKeyUsage=critical,codeSigning" -keyout "$work/key.pem" -out "$work/cert.pem" 2>/dev/null
password=$(/usr/bin/openssl rand -hex 24)
/usr/bin/openssl pkcs12 -export -inkey "$work/key.pem" -in "$work/cert.pem" -name "$name" \
    -passout "pass:$password" -out "$work/identity.p12"
security import "$work/identity.p12" -P "$password" -T /usr/bin/codesign
