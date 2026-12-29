#!/bin/bash
# Menguji perintah Kendali HP (sama dengan yang dikirim Jagaku di Mac) pada Android sungguhan di emulator, dengan PIN terpasang.
mkdir -p hasil; exec > >(tee hasil/log.txt) 2>&1
foto() { adb exec-out screencap -p > "hasil/$1.png"; echo "foto $1"; }
curl -sfLO https://github.com/Genymobile/scrcpy/releases/download/v5.2/scrcpy-linux-x86_64-v5.2.tar.gz && tar xzf scrcpy-linux-x86_64-v5.2.tar.gz
sudo apt-get install -y -q xvfb ffmpeg >/dev/null 2>&1; export ADB=$(which adb) DISPLAY=:9 SDL_VIDEODRIVER=x11 LIBGL_ALWAYS_SOFTWARE=1; Xvfb :9 -screen 0 1600x1200x24 >/dev/null 2>&1 & sleep 3
export ADB=$(which adb) DISPLAY=:9 SDL_VIDEODRIVER=x11 LIBGL_ALWAYS_SOFTWARE=1
S=$PWD/scrcpy-linux-x86_64-v5.2/scrcpy; D=$(adb get-serialno); echo "layar seri $D"
uji() { rm -f v.mp4; $S -s $D --no-terminal-title --window-height=900 "$@" > l.txt 2>&1 & P=$!; sleep 14; kill -TERM $P; for i in 1 2 3 4 5 6 7 8; do kill -0 $P 2>/dev/null || break; sleep 1; done; echo "layar == $*"; grep -E "ERROR|WARN|Texture|complete" l.txt; [ -f v.mp4 ] && { ls -l v.mp4 | awk '{print $5" byte"}'; ffprobe -v error -show_entries stream=codec_name,width,height,duration -of compact v.mp4; }; }
adb shell input keyevent KEYCODE_WAKEUP; adb shell wm dismiss-keyguard
uji "--window-title=Layar HP" --keep-active --max-size=1024 --max-fps=30 --no-audio --video-bit-rate=2M
uji "--window-title=Layar HP" --keep-active --max-size=1024 --max-fps=30 --no-audio --record=v.mp4 --video-bit-rate=2M
for m in "1280 3M" "1920 8M"; do set -- $m; uji "--window-title=Kamera HP" --video-source=camera --camera-facing=back --max-size=$1 --camera-ar=16:9 --orientation=90 --no-audio-playback --record=v.mp4 --audio-codec=aac --video-bit-rate=$2; done
foto z; adb shell "ip -f inet addr"; adb shell getprop ro.serialno; echo selesai
