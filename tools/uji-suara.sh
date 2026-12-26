#!/bin/bash
# Uji di CI: aplikasi sungguhan + mikrofon virtual. Perintah dikirim lewat berkas (hanya aktif bila JAGAKU_UJI diset).
A=build/Jagaku.app/Contents/MacOS/JagaTouchBar
D="$HOME/Library/Application Support/JagaTouchBar"; mkdir -p "$D"
export JAGAKU_UJI=/tmp/jagaku-uji; rm -rf $JAGAKU_UJI; mkdir -p $JAGAKU_UJI
V=$(say -v '?' | awk '/id_ID/{print $1; exit}'); echo "suara: ${V:-bawaan}"
bicara() { echo "== bicara: $1"; if [ -n "$V" ]; then say -v "$V" "$1"; else say "$1"; fi; }
perintah() { echo "== aksi: $1"; echo "$1" > $JAGAKU_UJI/perintah; sleep "${2:-2}"; hidup; }
hidup() { if pgrep -x JagaTouchBar >/dev/null; then tail -1 $JAGAKU_UJI/keadaan 2>/dev/null; else echo "!!! APLIKASI TERTUTUP"; mulai; fi; }
mulai() { $A > $JAGAKU_UJI/keluaran 2>&1 & sleep 6; }
mulai; hidup
perintah "halaman voice" 3
perintah "klik" 4
perintah "batal" 2
for i in 1 2 3 4; do perintah "klik" 1; perintah "klik" 1; done
perintah "batal" 2
perintah "halaman schedule" 2; perintah "klik" 3; bicara "jadwal hari ini apa aja"; sleep 5; hidup
bicara "jadwal besok apa aja"; sleep 6; hidup
sleep 20; hidup
bicara "tugas apa aja"; sleep 6; hidup
perintah "batal" 3
bicara "Hai Jaga"; sleep 4; hidup
bicara "jadwal sholat hari ini"; sleep 6; hidup
perintah "batal" 3
bicara "Hai Jaga, jadwal besok apa aja"; sleep 7; hidup
perintah "halaman voice" 2; perintah "klik" 3; hidup
SwitchAudioSource -t input -s "BlackHole 2ch"; perintah "batal" 2; perintah "klik" 3
echo "=== catatan"; cat $JAGAKU_UJI/keadaan | tail -80; echo "=== keluaran"; tail -40 $JAGAKU_UJI/keluaran
