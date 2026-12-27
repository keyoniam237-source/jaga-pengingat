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
perintah "batal" 2
echo "== tepuk tangan 2x"; python3 - <<'P'
import random,struct,wave,math
R=44100; o=[0.0]*int(R*1.2)
for s in (.3,.68):
    for i in range(int(R*.03)): o[int(s*R)+i]+=random.gauss(0,1)*math.exp(-i/R*260)*.55
w=wave.open('/tmp/tepuk.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes(b''.join(struct.pack('<h',int(max(-1,min(1,x))*32000)) for x in o)); w.close()
P
afplay /tmp/tepuk.wav; sleep 2; hidup; bicara "sholat maghrib jam berapa"; sleep 6; hidup
perintah "batal" 2; bicara "nanti kita makan bakso di depan yuk"; sleep 4; hidup
for q in "daftar belanja hari sabtu" "gym hari ini gerakannya apa" "catat ngopi dua puluh lima ribu"; do bicara "Hai Jaga, $q"; sleep 7; hidup; perintah "batal" 1; done
bicara "Hai Jaga, timer dua belas detik"; sleep 6; hidup; perintah "batal" 1; sleep 7; hidup; sleep 4; hidup; bicara "stop"; sleep 3; bicara "stop, stop"; sleep 4; perintah "batal" 1
bicara "Hai Jaga, mulai stopwatch"; sleep 6; hidup; perintah "ketik stop stopwatch" 2
bicara "Hai Jaga, analisis keuanganku"; sleep 7; hidup; perintah "batal" 1
perintah "ketik cuaca besok" 6; hidup; perintah "batal" 1; bicara "Hai Jaga, cuaca besok"; sleep 7; hidup; perintah "batal" 1
perintah "banner" 5; hidup; bicara "Hai Jaga, sudah sholat subuh"; sleep 8; hidup; perintah "batal" 1; perintah "ketik misi hari ini" 5; hidup; perintah "batal" 1
open -a TextEdit; sleep 5; perintah "tutupi" 2; perintah "luar" 1; bicara "Hai Jaga, jadwal hari ini"; sleep 7; perintah "luar" 1; perintah "batal" 1; perintah "ketik jadwal sholat" 5; perintah "luar" 1; sleep 25; perintah "luar" 1; bicara "Hai Jaga, sudah minum"; sleep 6; perintah "luar" 1; perintah "batal" 1; perintah "bukatutup" 1; pkill TextEdit; perintah "halaman schedule" 2; perintah "ketik jadwal hari ini" 4; perintah "luar" 1; perintah "batal" 1
perintah "ketik contoh gerakan push" 8; hidup; perintah "batal" 1; bicara "Hai Jaga, contoh gerakan pull"; sleep 8; hidup; perintah "batal" 1; bicara "Hai Jaga, contoh gerakan bench press"; sleep 8; hidup; perintah "batal" 1
perintah "ketik timer 3 detik" 12; perintah "batal" 1; perintah "klik" 1
perintah "halaman schedule" 2; perintah "laporan" 6; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do sleep 5; hidup; done; perintah "batal" 2; bicara "Hai Jaga, tugas"; sleep 6; hidup; perintah "batal" 1
perintah "halaman voice" 2; perintah "klik" 3; hidup
SwitchAudioSource -t input -s "BlackHole 2ch"; perintah "batal" 2; perintah "klik" 3
echo "=== catatan"; cat $JAGAKU_UJI/keadaan | tail -80; echo "=== keluaran"; tail -40 $JAGAKU_UJI/keluaran
