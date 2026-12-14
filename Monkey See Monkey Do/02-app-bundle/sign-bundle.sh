#!/usr/bin/env bash
# Signs the app bundle in this folder with your upload key, ready for Play Console.
#   bash sign-bundle.sh /path/to/monkeydo-upload.jks [key alias, default: upload]
# Needs Java (keytool and jarsigner), e.g. Temurin 21 from adoptium.net.
# Asks for the key's password; nothing is stored.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
keystore="${1:?Give the path to your upload key, e.g. bash sign-bundle.sh ~/keys/monkeydo-upload.jks}"
alias="${2:-upload}"
unsigned="$(ls "$here"/*-unsigned.aab 2>/dev/null | head -1)"
[ -n "$unsigned" ] || { echo "No *-unsigned.aab in $here" >&2; exit 1; }
signed="${unsigned%-unsigned.aab}.aab"
cp "$unsigned" "$signed"
jarsigner -keystore "$keystore" -sigalg SHA256withRSA -digestalg SHA-256 "$signed" "$alias"
jarsigner -verify "$signed" > /dev/null
echo "Signed and checked: $signed"
echo "Upload this file in Play Console."
