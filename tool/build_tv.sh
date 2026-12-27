#!/usr/bin/env bash
# Compile les APK de la télé dans <dossier> : tv.apk, en 32 bits, qui s'installe
# partout, et un autre pour les télés en 64 bits.
# Usage : tool/build_tv.sh <dossier>
set -euo pipefail

out=$(realpath -m "$1")
cd "$(dirname "$0")/.."
mkdir -p "$out"
build() {
  flutter build apk --release --target-platform "$1"
  cp build/app/outputs/flutter-apk/app-release.apk "$out/$2"
}
build android-arm tv.apk
build android-arm64 tv-arm64-v8a.apk
