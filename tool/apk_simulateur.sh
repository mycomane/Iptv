#!/usr/bin/env bash
# Retouche l'APK de démonstration pour l'Android simulé, jamais celui qu'on
# livre. La carte graphique simulée refuse EGL_CONTEXT_FLAGS_KHR, même à zéro
# (EGL_BAD_ATTRIBUTE), et mpv n'affiche alors aucune image. On remplace cette
# option par la fin de liste, puis on signe de nouveau.
#   tool/apk_simulateur.sh <fichier.apk>
set -eu
apk=$(realpath "$1")
tools=$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)
work=$(mktemp -d)
cd "$work"
unzip -q "$apk" lib/x86_64/libmpv.so
python3 - <<'P'
path = 'lib/x86_64/libmpv.so'
old = bytes.fromhex('0fb66b22b9fc300000')
data = open(path, 'rb').read()
assert data.count(old) == 1, 'libmpv a changé'
open(path, 'wb').write(data.replace(old, bytes.fromhex('0fb66b22b938300000')))
P
cp "$apk" a.apk
zip -q -0 a.apk lib/x86_64/libmpv.so
"$tools/zipalign" -f -P 16 4 a.apk b.apk
# Une clé jetable : cet APK ne sert qu'à l'essai.
keytool -genkeypair -keystore cle -storepass android -keypass android \
  -alias essai -keyalg RSA -keysize 2048 -validity 30 -dname CN=essai
"$tools/apksigner" sign --ks cle --ks-pass pass:android --out "$apk" b.apk
