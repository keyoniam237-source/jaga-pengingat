# Jaga Pengingat 2.0 ⏰🕌

Aplikasi Mac untuk jadwal harian, waktu sholat dan puasa, to-do, tasbih, timer fokus, dan pesan masuk. Semuanya tampil di **Touch Bar**, tersinkron ke cloud, dan bisa diatur dari HP.

## Pasang / perbarui

```bash
cd ~/Downloads/jaga-touchbar
bash build.sh install
```
Versi lama (Jaga TouchBar) otomatis diganti. Data jadwal kamu tetap ada.

## Fitur

| Gratis | Pro (uji coba 14 hari saat masuk akun) |
|---|---|
| Jadwal & alarm harian + catatan | Pesan WhatsApp/Telegram/Mail di Touch Bar |
| Waktu sholat Kemenag, 19 kota | Tasbih di Touch Bar |
| Puasa sunnah, mode Ramadhan (sahur, imsak, berbuka) | Timer fokus (Pomodoro) |
| To-do + centang dari Touch Bar | |
| Agenda di Touch Bar, hitung mundur sholat | |
| Banner di layar (untuk Mac tanpa Touch Bar) | |
| Sinkron online + versi HP | |

**Touch Bar:** ketuk tombol ⏰ di Control Strip untuk membuka menu: Agenda · To-do · Tasbih · Fokus · sholat berikutnya.

## Online dan offline
- Semua data disimpan dulu di Mac, jadi alarm & sholat tetap jalan tanpa internet.
- Begitu ada internet, perubahan otomatis dikirim (dicek tiap 60 detik dan saat Wi-Fi kembali).
- Kalau ada perubahan yang sama di dua perangkat, yang **terakhir diubah** yang dipakai.
- Masuk akun pakai **kode WhatsApp** (tanpa kata sandi). Maksimal 3 perangkat per akun.

## Teknis
- Server: Supabase project `jaga-toko`, tabel `pr_*` (terpisah dari Jaga Kasir), fungsi `jp-otp` untuk kirim kode lewat Fonnte.
- Mengubah paket pelanggan (oleh pemilik JAGA), lewat SQL Editor Supabase:
  ```sql
  update pr_accounts set plan = 'lifetime' where wa = '6281xxxxxxxx';
  -- atau Pro 1 tahun:
  update pr_accounts set plan = 'pro', plan_until = now() + interval '1 year' where wa = '6281xxxxxxxx';
  ```
- Touch Bar memakai API privat Apple (seperti MTMR/Pock), jadi tidak bisa dijual di App Store. Untuk dijual ke orang lain perlu Apple Developer ID (US$99/tahun) + notarisasi.
- Data lokal: `~/Library/Application Support/JagaTouchBar/`
- Versi HP: `web/index.html` (dipasang di jagapatner.my.id/pengingat setelah disetujui).
