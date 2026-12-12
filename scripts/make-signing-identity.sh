#!/bin/bash
# Creates a self-signed code-signing certificate called "arautils-dev" in your login keychain.
# It is only used to sign local builds so macOS privacy grants persist across rebuilds.
# macOS asks for your login password the first time codesign uses the key; choose "Always Allow".
set -euo pipefail

name="arautils-dev"
keychain="$HOME/Library/Keychains/login.keychain-db"

if security find-certificate -c "$name" "$keychain" >/dev/null 2>&1; then
    echo "$name already exists"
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
