#!/bin/bash
# Menguji perintah Kendali HP (sama dengan yang dikirim Jagaku di Mac) pada Android sungguhan di emulator, dengan PIN terpasang.
mkdir -p hasil; exec > >(tee hasil/log.txt) 2>&1
foto() { adb exec-out screencap -p > "hasil/$1.png"; echo "foto $1"; }
curl -sfLO https://github.com/Genymobile/scrcpy/releases/download/v5.2/scrcpy-linux-x86_64-v5.2.tar.gz && tar xzf scrcpy-linux-x86_64-v5.2.tar.gz
sudo apt-get install -y -q xvfb ffmpeg >/dev/null 2>&1; export ADB=$(which adb) DISPLAY=:9 SDL_VIDEODRIVER=x11 LIBGL_ALWAYS_SOFTWARE=1; Xvfb :9 -screen 0 1600x1200x24 >/dev/null 2>&1 & sleep 3
export ADB=$(which adb) DISPLAY=:9 SDL_VIDEODRIVER=x11 LIBGL_ALWAYS_SOFTWARE=1
S=$PWD/scrcpy-linux-x86_64-v5.2/scrcpy; D=$(adb get-serialno); echo "layar seri $D"
B='input keyevent KEYCODE_WAKEUP; wm dismiss-keyguard'
adb shell locksettings set-pin 2580; adb shell input keyevent KEYCODE_SLEEP; sleep 3
kunci() { adb shell dumpsys window | grep -m1 -oE "mDreamingLockscreen=\w+|isKeyguardShowing=\w+|mShowingLockscreen=\w+" ; adb shell dumpsys activity activities | grep -m1 -E "mKeyguardShowing=|KeyguardShowing"; }
echo "== layar terkunci"; kunci
adb shell "$B"; $S -s $D --no-terminal-title --window-height=1000 "--window-title=Layar HP" --keep-active --max-size=1920 --no-audio > l1.txt 2>&1 & P=$!; sleep 14
import -window root hasil/a-pin.png 2>/dev/null || (sudo apt-get install -y -q imagemagick x11-apps >/dev/null 2>&1; import -window root hasil/a-pin.png)
adb shell input text 2580; adb shell input keyevent ENTER; sleep 4; echo "layar sesudah PIN"; kunci; import -window root hasil/b-terbuka.png
adb shell "$(cat <<'Q'
a=$(cmd package resolve-activity --brief -c android.intent.category.LAUNCHER com.vivo.gallery 2>/dev/null | tail -1); case "$a" in */*) am start -n "$a";; *) o=$(am start -a android.intent.action.MAIN -c android.intent.category.APP_GALLERY 2>&1); case "$o" in *Error*) am start -a android.intent.action.VIEW -d content://media/external/images/media;; esac;; esac
Q
)"; sleep 8; adb shell dumpsys activity activities | grep -m1 topResumedActivity; import -window root hasil/c-galeri.png
kill -TERM $P; sleep 3; kill -0 $P 2>/dev/null && echo "layar GAGAL tutup" || echo "layar tertutup rapi"; grep -E "ERROR|Texture|WARN" l1.txt
adb shell input keyevent KEYCODE_SLEEP; sleep 2; echo "layar sesudah kunci"; kunci
$S -s $D --list-cameras 2>&1 | grep camera-id
kam() { adb shell input keyevent KEYCODE_WAKEUP; rm -f v.mp4; $S -s $D --no-terminal-title --window-height=1000 "--window-title=Kamera HP" --video-source=camera --camera-facing=$1 --max-size=$2 --camera-ar=16:9 --orientation=$3 --no-audio-playback --record=v.mp4 --video-bit-rate=20M --audio-codec=aac > l2.txt 2>&1 & P=$!; sleep 16; import -window root hasil/$4.png; kill -TERM $P; for i in 1 2 3 4 5 6 7 8; do kill -0 $P 2>/dev/null || break; sleep 1; done; echo "layar kamera $1 $2:"; grep -E "ERROR|WARN|Texture|Recording" l2.txt; ffprobe -v error -show_entries stream=codec_name,width,height,duration:stream_side_data=rotation -of compact v.mp4; }
adb shell "$B"; kam back 1920 90 d-kamera; kam back 3840 90 f-kamera-4k; kam front 1920 270 e-kamera-depan
grep -vE "^$" l2.txt | tail -15; echo selesai
