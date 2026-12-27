#!/usr/bin/env bash
# Publie un APK sur la branche `tv`, puis l'annonce aux applis installées.
# Usage : tool/publish_tv.sh <apk> "<nouveautés en une phrase>"
set -euo pipefail

apk=$(realpath "$1")
notes=$2
cd "$(dirname "$0")/.."
version=$(sed -n 's/^version: \([0-9.]*\)+.*/\1/p' pubspec.yaml)
work=$(mktemp -d)
git fetch -q origin tv
git worktree add -q --detach "$work/tv" origin/tv
trap 'git worktree remove --force "$work/tv"; rmdir "$work"' EXIT
cd "$work/tv"

cp "$apk" tv.apk
git add tv.apk
git commit -q -m "Version $version" ${TRAILERS:+-m "$TRAILERS"}

# `version.json` nomme le commit de l'APK : l'appli ne peut pas recevoir
# l'ancien fichier par le cache.
python3 - "$version" "$(git rev-parse HEAD)" "$(sha256sum tv.apk | cut -d' ' -f1)" "$notes" <<'PY'
import json, sys
keys = ("version", "commit", "sha256", "notes")
with open("version.json", "w") as f:
    json.dump(dict(zip(keys, sys.argv[1:])), f, ensure_ascii=False, indent=2)
PY
git add version.json
git commit -q -m "Annonce de la version $version" ${TRAILERS:+-m "$TRAILERS"}
git push origin HEAD:tv
