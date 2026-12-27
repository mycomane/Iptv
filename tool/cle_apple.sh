#!/bin/bash
# Écrit la clé App Store Connect dans le fichier donné, puis vérifie les secrets
# sans jamais les afficher. Voir cle_apple.py.
set -euo pipefail
umask 077
bad=0
if python3 "$(dirname "$0")/cle_apple.py" "$1"; then
  openssl pkey -in "$1" -noout 2> /dev/null || { echo "ASC_KEY_P8 : clé abîmée"; bad=1; }
else
  bad=1
fi
[[ "$APPLE_TEAM_ID" =~ ^[A-Z0-9]{10}$ ]] || { echo "APPLE_TEAM_ID : 10 lettres majuscules ou chiffres attendus"; bad=1; }
[[ "$ASC_KEY_ID" =~ ^[A-Z0-9]{10}$ ]] || { echo "ASC_KEY_ID : 10 lettres majuscules ou chiffres attendus"; bad=1; }
[[ "$ASC_ISSUER_ID" =~ ^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$ ]] || { echo "ASC_ISSUER_ID : 36 caractères avec 4 tirets attendus"; bad=1; }
[ "$bad" = 0 ] || { rm -f "$1"; exit 1; }
