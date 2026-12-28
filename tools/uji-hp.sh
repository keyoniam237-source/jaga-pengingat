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
adb shell am start -a id.jaga.jagaku.SETEL -n $P/.HoloActivity; sleep 9; foto 1-setelan
S=$(adb shell wm size | grep -oP '\d+x\d+' | tail -1); W=${S%x*}; H=${S#*x}; echo "layar $W x $H"
adb shell input tap $((W/2)) $((H*685/1000)); sleep 3; foto 2-bola-dinyalakan
adb shell run-as $P cat shared_prefs/jagaku.xml | grep bola
adb shell input keyevent BACK; sleep 3; foto 3-bola-kecil
adb shell dumpsys activity services $P | grep -E "BolaService|isForeground|types=" | head -5
adb shell input tap $((W-45)) $((H*65/100)); sleep 5; foto 4-diketuk
adb shell dumpsys activity activities | grep -E "topResumedActivity|mResumedActivity" | head -2
sleep 8; foto 5-setelah-diam
adb shell input keyevent BACK; sleep 2; foto 6-ditutup
adb shell am start -a android.intent.action.ASSIST -n $P/.HoloActivity; sleep 4; foto 7-asisten
adb logcat -d | grep -E "AndroidRuntime|FATAL|chromium.*(ERROR|Uncaught)|BolaService" | head -30 > hasil/log.txt; cat hasil/log.txt
