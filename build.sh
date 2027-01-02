#!/bin/bash
# Build "Jagaku.app"
#   bash build.sh           -> build untuk Mac ini (folder build/)
#   bash build.sh install   -> build + pasang ke /Applications + jalankan
#   bash build.sh dmg       -> build universal (Intel + Apple Silicon) + JagaPengingat.dmg
set -euo pipefail
cd "$(dirname "$0")"

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "❌ Swift belum terpasang. Jalankan dulu:  xcode-select --install"
  exit 1
fi

MODE="${1:-}"
NAME="Jagaku"
APP="build/$NAME.app"
BIN="$APP/Contents/MacOS/JagaTouchBar"

rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

compile() {  # $1 = arsitektur, $2 = file output
  echo "🔨 Compile $1 …"
  if ! xcrun swiftc -O -swift-version 5 \
    -target "$1-apple-macos12.0" \
    -import-objc-header Sources/TouchBarPrivate.h \
    -framework AppKit -framework SwiftUI -framework ServiceManagement -framework Network -framework Security -framework CoreLocation -framework Speech -framework AVFoundation -framework Carbon -framework WebKit -framework Vision \
    -lsqlite3 \
    Sources/*.swift \
    -o "$2" > "build/build-$1.log" 2>&1; then
    echo ""
    echo "❌ Build gagal ($1):"
    echo "------------------------------------------------------------"
    grep -A4 "error:" "build/build-$1.log" | head -120
    echo "------------------------------------------------------------"
    exit 1
  fi
}

if [[ "$MODE" == "dmg" ]]; then
  compile arm64 build/JagaTouchBar-arm64
  compile x86_64 build/JagaTouchBar-x86_64
  lipo -create build/JagaTouchBar-arm64 build/JagaTouchBar-x86_64 -output "$BIN"
else
  compile "$(uname -m)" "$BIN"
fi

cp Resources/Info.plist "$APP/Contents/Info.plist"
cp -R Resources/ibadah "$APP/Contents/Resources/"
cp -R Resources/jarvis "$APP/Contents/Resources/"
cp -R Resources/bunyi "$APP/Contents/Resources/"
cp Resources/maskot-*.png Resources/MenuIcon*.png "$APP/Contents/Resources/" 2>/dev/null || true

# Ikon aplikasi
if [[ -f Resources/AppIcon.png ]]; then
  ICONSET="build/AppIcon.iconset"
  mkdir -p "$ICONSET"
  for s in 16 32 128 256 512; do
    sips -z $s $s Resources/AppIcon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null 2>&1 || true
    d=$((s*2))
    sips -z $d $d Resources/AppIcon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null 2>&1 || true
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns" >/dev/null 2>&1 || true
fi

# Identitas tetap antar-update, supaya izin Mikrofon & Pengenalan Ucapan tidak hilang setiap kali dipasang ulang.
codesign --force --deep --sign - --identifier id.jaga.touchbar -r='designated => identifier "id.jaga.touchbar"' "$APP" >/dev/null 2>&1 \
  || codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true
echo "✅ Jadi: $APP"

if [[ "$MODE" == "install" ]]; then
  pkill -x JagaTouchBar 2>/dev/null || true
  sleep 1
  rm -rf "/Applications/Jaga TouchBar.app" "/Applications/$NAME.app"
  cp -R "$APP" /Applications/
  rm -rf "$APP"   # jangan sampai ada salinan kedua yang ikut terbuka
  open "/Applications/$NAME.app"
  echo "🚀 Terpasang di /Applications dan sudah berjalan."
fi

if [[ "$MODE" == "dmg" ]]; then
  STAGE="build/dmg"
  mkdir -p "$STAGE"
  cp -R "$APP" "$STAGE/"
  ln -s /Applications "$STAGE/Applications"
  cat > "$STAGE/Cara memasang.txt" <<'TXT'
CARA MEMASANG JAGA PENGINGAT

1. Seret ikon "Jagaku" ke folder "Applications".
2. Buka Launchpad atau folder Aplikasi, lalu klik dua kali "Jagaku".
3. Kalau muncul peringatan "tidak dapat dibuka":
   buka Pengaturan Sistem → Privasi & Keamanan → gulir ke bawah →
   klik "Buka Saja" (Open Anyway) di samping Jagaku.
   Ini hanya sekali saja.

Bantuan: jagapatner.my.id
TXT
  hdiutil create -volname "$NAME" -srcfolder "$STAGE" -ov -format UDZO build/JagaPengingat.dmg >/dev/null
  echo "📦 DMG: build/JagaPengingat.dmg"
fi
