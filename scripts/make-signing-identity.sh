#!/bin/bash
# Creates a self-signed code-signing certificate called "arautils-dev" in your login keychain.
# It is only used to sign local builds so macOS privacy grants persist across rebuilds.
#
# Asks for your login password once, in the terminal, to let Apple's codesign use this one key
# without a dialog at every build. Safe to run again: it keeps an existing certificate and repairs
# that setting.
set -euo pipefail

name="arautils-dev"
keychain="$HOME/Library/Keychains/login.keychain-db"

# Naming codesign as a trusted program (-T below) is not enough: macOS also checks the key's
# partition list, and an imported key lists only "apple-tool:". codesign belongs to "apple:".
allow_codesign() {
    echo "Letting codesign use $name without asking. Enter your login password:"
    security set-key-partition-list -S apple-tool:,apple: -s -l "$name" "$keychain" >/dev/null
    echo "Done: builds will no longer ask for your password."
}

if security find-certificate -c "$name" "$keychain" >/dev/null 2>&1; then
    echo "$name already exists"
    allow_codesign
    exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

cat > "$work/config" <<CONFIG
[req]
distinguished_name=dn
x509_extensions=ext
prompt=no
[dn]
CN=$name
[ext]
basicConstraints=critical,CA:false
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,codeSigning
CONFIG

/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -keyout "$work/key.pem" -out "$work/cert.pem" -config "$work/config" 2>/dev/null
passphrase="$(/usr/bin/openssl rand -hex 12)"
/usr/bin/openssl pkcs12 -export -inkey "$work/key.pem" -in "$work/cert.pem" -name "$name" \
    -out "$work/identity.p12" -passout "pass:$passphrase"
security import "$work/identity.p12" -k "$keychain" -P "$passphrase" -T /usr/bin/codesign
echo "Created $name"
allow_codesign
