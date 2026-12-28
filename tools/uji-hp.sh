#!/bin/bash
# Pasang di emulator, buka Jaga di atas aplikasi lain, dan ambil gambarnya. Memakai data contoh karangan.
mkdir -p hasil; P=id.jaga.jagaku
foto() { adb exec-out screencap -p > "hasil/$1.png"; echo "foto $1"; }
adb install -r android/app/build/outputs/apk/debug/app-debug.apk
adb logcat -c
adb shell pm grant $P android.permission.RECORD_AUDIO
adb shell pm grant $P android.permission.POST_NOTIFICATIONS
adb shell appops set $P SYSTEM_ALERT_WINDOW allow
adb shell am start -a android.settings.SETTINGS; sleep 5
adb shell am start -a id.jaga.jagaku.SETEL -n $P/.HoloActivity; sleep 25; foto 1-setelan
S=$(adb shell wm size | grep -oP '\d+x\d+' | tail -1); W=${S%x*}; H=${S#*x}; echo "layar $W x $H"
adb shell input tap $((W/2)) $((H*685/1000)); sleep 6; foto 2-bola-dinyalakan
adb shell run-as $P cat shared_prefs/jagaku.xml | grep bola
adb shell input keyevent HOME; sleep 8; foto 3-bola-kecil
adb shell dumpsys window windows | grep -E "Window #.*jagaku|mViewVisibility.*" | grep -A1 jagaku | head -6
adb shell input tap $((W-45)) $((H*635/1000)); sleep 12; foto 4-diketuk
adb shell dumpsys activity activities | grep -E "topResumedActivity" | head -1
adb shell input keyevent BACK; sleep 3
n=5; while read -r J <&3; do adb shell am start -n $P/.HoloActivity --es uji "$J" >/dev/null; sleep 13; foto $n-jawaban; n=$((n+1)); done 3< tools/contoh-hp.b64
adb shell input tap $((W/2)) 300; sleep 3; foto 8-ditutup
adb logcat -d | grep -E "AndroidRuntime|FATAL|chromium.*(ERROR|Uncaught)|BolaService" | head -30 > hasil/log.txt; cat hasil/log.txt
