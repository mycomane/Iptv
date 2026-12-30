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
while [ $still -lt 260 ]; do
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
if [ "$photo" = fin ] && [ "${TELE:-false}" = true ]; then
  # Quitter une chaîne détruit la couche de l'image; revenir la refait.
  adb shell input keyevent HOME
  sleep 6
  adb exec-out screencap -p > "$out/$n-quittee.png"
  adb shell am start -n $app/.MainActivity
  sleep 15
  adb exec-out screencap -p > "$out/$((n + 1))-retour.png"
  adb shell dumpsys SurfaceFlinger > "$out/couches.txt"
  adb logcat -d > "$out/journal.txt"
  exit 0
fi
if [ "$photo" = fin ]; then
  # Quitter l'appli pendant une chaîne : l'image continue dans un coin.
  shot() { adb exec-out screencap -p > "$out/$n-$1.png"; n=$((n + 1)); }
  # Trivue tient-elle encore le son? Sinon, elle a cessé de jouer.
  sound() { echo "$1 : $(adb shell dumpsys audio | grep -A6 'Audio Focus stack' | grep -c "pack: $app")" >> "$out/son.txt"; }
  # Le milieu de la petite fenêtre.
  middle() {
    adb shell dumpsys activity activities | tr -d '\r' \
      | grep -oE 'mBounds=Rect\([^)]*\).*mWindowingMode=pinned' | head -1 \
      | sed -E 's/^mBounds=Rect\(([0-9]+), ([0-9]+) - ([0-9]+), ([0-9]+)\).*/\1 \2 \3 \4/' \
      | awk '{print int(($1 + $3) / 2), int(($2 + $4) / 2)}'
  }
  adb shell input keyevent HOME
  sleep 6
  shot fenetre
  sound 'petite fenêtre'
  adb shell input tap $(middle)
  sleep 1
  shot fenetre-boutons
  # Le même signal que le bouton pause.
  adb shell am broadcast -a $app.PETITE_FENETRE -p $app
  sleep 2
  shot fenetre-pause
  sleep 3
  shot fenetre-pause2
  sound pause
  adb shell am broadcast -a $app.PETITE_FENETRE -p $app
  sleep 5
  shot fenetre-reprise
  sound reprise
  adb shell input keyevent SLEEP
  sleep 5
  sound 'écran éteint'
  adb shell input keyevent WAKEUP
  adb shell wm dismiss-keyguard
  sleep 12
  shot fenetre-reveil
  sound réveil
  # La jeter vers le bas la ferme.
  adb shell input swipe $(middle) 540 2390 900
  sleep 4
  shot fermee
  sound fermée
  adb shell am start -n $app/.MainActivity
  sleep 12
  shot retour
  sound retour
  adb logcat -d > "$out/journal.txt"
  cat "$out/son.txt"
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
