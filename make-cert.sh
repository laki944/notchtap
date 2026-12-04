#!/bin/zsh
# Creates a free self-signed code-signing certificate "NotchTap Self-Signed"
# and adds it to your login keychain. Run it ONCE.
#
# Why: with a stable signature macOS treats every new build as the same app —
# notification permission is kept and Keychain doesn't ask again.
# (Gatekeeper still warns other people on first launch — only a Developer ID fixes that.)
#
# macOS will ask for your password to trust the certificate for code signing.
set -e
NAME="NotchTap Self-Signed"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-identity -p codesigning | grep -q "$NAME"; then
  echo "✓ Certificate \"$NAME\" already exists."
  exit 0
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/cfg" <<EOF
[ req ]
distinguished_name = dn
x509_extensions = ext
prompt = no
[ dn ]
CN = $NAME
[ ext ]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF

/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$TMP/cfg" \
  -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2>/dev/null
/usr/bin/openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -name "$NAME" \
  -out "$TMP/id.p12" -passout pass:notchtap

security import "$TMP/id.p12" -k "$KEYCHAIN" -P notchtap -T /usr/bin/codesign
echo "▸ macOS will now ask for your password to trust the certificate for code signing…"
security add-trusted-cert -r trustRoot -p codeSign -k "$KEYCHAIN" "$TMP/cert.pem"

if security find-identity -p codesigning | grep -q "$NAME"; then
  echo "✓ Done. ./build.sh will use it from now on."
else
  echo "✗ Certificate imported, but codesign can't see it. Check Keychain Access → login → \"$NAME\"."
  exit 1
fi
