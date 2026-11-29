#!/bin/zsh
# Creates a local code-signing identity for Motion in the login keychain (once): a private key that
# never leaves the keychain and a self-signed certificate limited to code signing. Signing with it
# gives Motion a designated requirement anchored to that certificate, so macOS keeps its Screen
# Recording and Input Monitoring permissions across rebuilds, and nothing without the key can claim
# them. Remove it with: security delete-identity -c "omarchy-macos local code signing"
set -e
NAME="omarchy-macos local code signing"
if security find-certificate -c "$NAME" >/dev/null 2>&1; then print "identity exists: $NAME"; exit 0; fi
umask 077
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/cfg" <<CFG
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CFG
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$tmp/cfg" \
  -keyout "$tmp/key.pem" -out "$tmp/cert.pem" 2>/dev/null
pass=$(/usr/bin/openssl rand -hex 16)
/usr/bin/openssl pkcs12 -export -inkey "$tmp/key.pem" -in "$tmp/cert.pem" -name "$NAME" \
  -passout "pass:$pass" -out "$tmp/id.p12" 2>/dev/null
# only codesign may use the key without asking
security import "$tmp/id.p12" -k "$HOME/Library/Keychains/login.keychain-db" -P "$pass" -T /usr/bin/codesign >/dev/null
print "created identity: $NAME"
