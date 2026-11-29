#!/bin/bash
# Pemasang otomatis Jaga Pengingat untuk Mac
# Pakai:  curl -fsSL https://raw.githubusercontent.com/keyoniam237-source/jaga-pengingat/main/install.sh | bash
set -e

URL="https://github.com/keyoniam237-source/jaga-pengingat/releases/download/latest/JagaPengingat.dmg"
APP="/Applications/Jaga Pengingat.app"
TMP="$(mktemp -d)"

echo ""
echo "⏰  Jaga Pengingat — pemasang otomatis"
echo ""
echo "⬇️   Mengunduh…"
curl -fL --progress-bar "$URL" -o "$TMP/JagaPengingat.dmg"

echo "📦  Memasang ke folder Aplikasi…"
MNT="$(hdiutil attach -nobrowse -readonly "$TMP/JagaPengingat.dmg" | tail -1 | awk -F'\t' '{print $NF}')"

pkill -x JagaTouchBar 2>/dev/null || true
sleep 1

copy_app() {
  rm -rf "$APP" "/Applications/Jaga TouchBar.app" && cp -R "$MNT/Jaga Pengingat.app" /Applications/
}
if ! copy_app 2>/dev/null; then
  echo "🔑  Butuh izin admin — masukkan password Mac (tidak terlihat saat diketik), lalu Enter:"
  sudo rm -rf "$APP" "/Applications/Jaga TouchBar.app"
  sudo cp -R "$MNT/Jaga Pengingat.app" /Applications/
fi

hdiutil detach "$MNT" -quiet 2>/dev/null || true
xattr -cr "$APP" 2>/dev/null || sudo xattr -cr "$APP" 2>/dev/null || true
rm -rf "$TMP"

echo "🚀  Membuka Jaga Pengingat…"
open "$APP"
echo ""
echo "✅  Selesai! Jaga Pengingat sudah terpasang di folder Aplikasi dan sedang terbuka."
echo "    Lain kali cukup buka dari Launchpad. Jalankan perintah yang sama untuk memperbarui."
echo ""
