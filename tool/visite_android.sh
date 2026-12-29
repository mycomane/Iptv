#!/usr/bin/env bash
# Installe l'appli de démonstration dans l'Android simulé et range ses photos.
#   tool/visite_android.sh <dossier>
set -u
out=$1
app=com.mycomane.iptv
mkdir -p "$out"
adb uninstall $app > /dev/null 2>&1
adb install -r build/app/outputs/flutter-apk/app-debug.apk || exit 1
adb logcat -c
# L'écran d'ouverture passe vite : on le filme, en clair puis en sombre.
for mode in no yes; do
  adb shell cmd uimode night $mode
  adb shell "screenrecord --time-limit 8 /sdcard/$mode.mp4" &
  sleep 2
  adb shell am start -n $app/.MainActivity
  wait $!
  sleep 1
  adb pull "/sdcard/$mode.mp4" "$out/ouverture-$mode.mp4"
  adb shell am force-stop $app
  adb shell rm -f /data/data/$app/files/demo
done
adb logcat -c
adb shell am start -W -n $app/.MainActivity
n=10
still=0
while [ $still -lt 200 ]; do
  sleep 0.5
  photo=$(adb shell cat /data/data/$app/files/demo 2> /dev/null | tr -d '\r')
  [ "$photo" = fin ] && break
  if [ -z "$photo" ]; then
    still=$((still + 1))
    continue
  fi
  still=0
  adb exec-out screencap -p > "$out/$n-$photo.png"
  adb shell rm /data/data/$app/files/demo
  n=$((n + 1))
done
adb logcat -d > "$out/journal.txt"
if [ "$photo" = fin ]; then
  # Changer la langue de l'appli sans la relancer, comme dans les réglages.
  adb shell cmd locale set-app-locales $app --locales fr-CA
  sleep 5
  adb exec-out screencap -p > "$out/$n-francais.png"
  adb shell am start -a android.settings.APP_LOCALE_SETTINGS -d package:$app
  sleep 5
  adb exec-out screencap -p > "$out/$((n + 1))-reglages.png"
  exit 0
fi
# Figée : où est rendu chaque fil?
adb exec-out screencap -p > "$out/$n-figee.png"
adb shell "debuggerd -b \$(pidof $app)" > "$out/fils.txt"
exit 1
