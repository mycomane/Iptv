#!/bin/bash
# Écrit la clé App Store Connect dans le fichier donné, puis vérifie les secrets
# sans jamais les afficher. ASC_KEY_P8 est le texte du .p8, ou ce fichier en base64.
set -euo pipefail
umask 077
if [[ "$ASC_KEY_P8" == *"BEGIN PRIVATE KEY"* ]]; then
  printf '%s\n' "$ASC_KEY_P8" > "$1"
else
  printf '%s' "$ASC_KEY_P8" | tr -d '[:space:]' | openssl base64 -d -A > "$1" 2> /dev/null || true
fi
bad=0
openssl pkey -in "$1" -noout 2> /dev/null || { echo "ASC_KEY_P8 : clé illisible"; bad=1; }
[[ "$APPLE_TEAM_ID" =~ ^[A-Z0-9]{10}$ ]] || { echo "APPLE_TEAM_ID : 10 lettres majuscules ou chiffres attendus"; bad=1; }
[[ "$ASC_KEY_ID" =~ ^[A-Z0-9]{10}$ ]] || { echo "ASC_KEY_ID : 10 lettres majuscules ou chiffres attendus"; bad=1; }
[[ "$ASC_ISSUER_ID" =~ ^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$ ]] || { echo "ASC_ISSUER_ID : 36 caractères avec 4 tirets attendus"; bad=1; }
[ "$bad" = 0 ] || { rm -f "$1"; exit 1; }
