#!/usr/bin/env bash
# Publie les APK de tool/build_tv.sh sur la branche `tv`, puis les annonce aux
# applis installées.
# Usage : tool/publish_tv.sh <dossier> "<nouveautés en une phrase>"
set -euo pipefail

apks=$(realpath "$1")
notes=$2
cd "$(dirname "$0")/.."
version=$(sed -n 's/^version: \([0-9.]*\)+.*/\1/p' pubspec.yaml)
work=$(mktemp -d)
git fetch -q origin tv
git worktree add -q --detach "$work/tv" origin/tv
trap 'git worktree remove --force "$work/tv"; rmdir "$work"' EXIT
cd "$work/tv"

cp "$apks"/tv{,-arm64-v8a}.apk .
git add ./*.apk
git commit -q -m "Version $version" ${TRAILERS:+-m "$TRAILERS"}

# `version.json` nomme le commit des APK : l'appli ne peut pas recevoir
# l'ancien fichier par le cache.
python3 - "$version" "$(git rev-parse HEAD)" "$notes" <<'PY'
import hashlib, json, sys
version, commit, notes = sys.argv[1:]
def sha(name):
    with open(name, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()
with open("version.json", "w") as f:
    json.dump({
        "version": version,
        "commit": commit,
        "sha256": sha("tv.apk"),
        "files": {"arm64-v8a": sha("tv-arm64-v8a.apk")},
        "notes": notes,
    }, f, ensure_ascii=False, indent=2)
PY
git add version.json
git commit -q -m "Annonce de la version $version" ${TRAILERS:+-m "$TRAILERS"}
git push origin HEAD:tv
