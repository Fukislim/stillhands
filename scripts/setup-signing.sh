#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

NAME="Stillhands Local Signing"
KEYCHAIN="$HOME/Library/Keychains/stillhands-signing.keychain-db"
OPENSSL=/usr/bin/openssl

[[ -f .env ]] && source .env
if [[ -z "${STILLHANDS_KEYCHAIN_PASSWORD:-}" ]]; then
    STILLHANDS_KEYCHAIN_PASSWORD=$("$OPENSSL" rand -hex 32)
    (umask 077; echo "STILLHANDS_KEYCHAIN_PASSWORD=$STILLHANDS_KEYCHAIN_PASSWORD" >> .env)
    chmod 600 .env
fi
PASSWORD=$STILLHANDS_KEYCHAIN_PASSWORD

if [[ -f "$KEYCHAIN" ]]; then
    echo "Signing keychain already exists: $KEYCHAIN"
    exit 0
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

"$OPENSSL" req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -keyout "$tmp/key.pem" -out "$tmp/cert.pem" -subj "/CN=$NAME" \
    -addext "basicConstraints=critical,CA:false" \
    -addext "keyUsage=critical,digitalSignature" \
    -addext "extendedKeyUsage=critical,codeSigning" 2>/dev/null

"$OPENSSL" pkcs12 -export -inkey "$tmp/key.pem" -in "$tmp/cert.pem" \
    -name "$NAME" -out "$tmp/identity.p12" -passout "pass:$PASSWORD"

trap 'rm -rf "$tmp"; security delete-keychain "$KEYCHAIN"' EXIT
security create-keychain -p "$PASSWORD" "$KEYCHAIN"
security set-keychain-settings "$KEYCHAIN"
security unlock-keychain -p "$PASSWORD" "$KEYCHAIN"
security import "$tmp/identity.p12" -k "$KEYCHAIN" -P "$PASSWORD" -T /usr/bin/codesign >/dev/null
security set-key-partition-list -S apple-tool:,apple: -s -k "$PASSWORD" "$KEYCHAIN" >/dev/null
trap 'rm -rf "$tmp"' EXIT

echo "Created \"$NAME\" in $KEYCHAIN"
