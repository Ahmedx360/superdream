#!/bin/bash
# Install on a running emulator, play the sample, rotate, leave and resume. Usage: smoke.sh APK SHOTS_DIR
set -euo pipefail
apk=$1 shots=$2; mkdir -p "$shots"
trap 'adb logcat -d > "$shots/logcat.txt"; adb exec-out screencap -p > "$shots/last.png"' EXIT

shot() { adb exec-out screencap -p > "$shots/$1.png"; }
alive() { adb shell pidof app.console >/dev/null || { echo "The app is not running ($1)"; exit 1; }; }
tap() {  # Tap the view whose text contains $1.
  local xy=
  for _ in $(seq 20); do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
    xy=$(adb shell cat /sdcard/ui.xml | python3 -c '
import re,sys,xml.etree.ElementTree as E
for n in E.fromstring(sys.stdin.read()).iter("node"):
    if sys.argv[1] in n.get("text",""):
        a,b,c,d=map(int,re.findall(r"\d+",n.get("bounds"))); print((a+c)//2,(b+d)//2); break
' "$1" 2>/dev/null || true)
    [ -n "$xy" ] && break
    sleep 2
  done
  [ -n "$xy" ] || { echo "No \"$1\" on screen"; exit 1; }
  adb shell input tap $xy
}

adb logcat -c
adb install -r "$apk"
adb shell settings put secure immersive_mode_confirmations confirmed
adb shell am start -W -n app.console/.MainActivity
sleep 3; shot 1-library
tap "Sunseed sample"
sleep 2
tap "Sunseed"
sleep 8; alive "after starting the game"; shot 2-portrait
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 5; alive "after rotating"; shot 3-landscape
adb shell settings put system user_rotation 0
sleep 3
adb shell input keyevent KEYCODE_HOME
sleep 3
adb shell am start -W -n app.console/.MainActivity
sleep 4; alive "after returning"; shot 4-returned
adb shell input keyevent KEYCODE_BACK
sleep 3; alive "after going back"; shot 5-library
tap "Quick resume ready"
sleep 5; alive "after resuming"; shot 6-resumed
! adb logcat -d | grep -E "FATAL EXCEPTION|Fatal signal.*app\.console|UnsatisfiedLinkError"
echo "Smoke test passed"
