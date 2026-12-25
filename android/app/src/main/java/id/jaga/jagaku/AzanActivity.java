package id.jaga.jagaku;

import android.app.Activity;
import android.app.AlertDialog;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.media.AudioAttributes;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.provider.MediaStore;
import android.widget.Toast;

import java.io.InputStream;
import java.io.OutputStream;

/**
 * Pilih file azan dari HP untuk notifikasi waktu sholat (dibuka dari tekan-lama ikon Jagaku).
 * File disalin ke folder Notifikasi HP supaya bisa diputar sistem. Butuh Android 10+.
 */
public class AzanActivity extends Activity {
    private static final int PILIH = 1;

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        if (Build.VERSION.SDK_INT < 29) { pesan("Pilihan suara azan butuh Android 10 ke atas."); finish(); return; }
        if (b == null) menu();
    }

    private void menu() {
        String[] isi = {"Pilih file azan", "Coba bunyikan", "Pakai suara biasa"};
        new AlertDialog.Builder(this, android.R.style.Theme_Material_Light_Dialog_Alert)
                .setTitle("Suara azan")
                .setItems(isi, (d, w) -> {
                    if (w == 0) pilih();
                    else if (w == 1) { coba(); finish(); }
                    else { hapus(this); pesan("Waktu sholat memakai suara biasa lagi."); finish(); }
                })
                .setOnCancelListener(d -> finish())
                .show();
    }

    private void pilih() {
        Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("audio/*");
        try { startActivityForResult(i, PILIH); } catch (Exception e) { pesan("HP ini tidak bisa membuka pemilih file."); finish(); }
    }

    @Override
    protected void onActivityResult(int req, int res, Intent data) {
        super.onActivityResult(req, res, data);
        if (req != PILIH || res != RESULT_OK || data == null || data.getData() == null) { finish(); return; }
        try {
            pasang(data.getData());
            pesan("Azan terpasang untuk waktu sholat.");
        } catch (Exception e) {
            pesan("File itu tidak bisa dipakai. Coba file MP3 lain.");
        }
        finish();
    }

    private void pasang(Uri asal) throws Exception {
        ContentResolver cr = getContentResolver();
        String jenis = cr.getType(asal);
        if (jenis == null) jenis = "audio/mpeg";
        String id = "azan-" + System.currentTimeMillis();
        ContentValues v = new ContentValues();
        v.put(MediaStore.MediaColumns.DISPLAY_NAME, id);
        v.put(MediaStore.MediaColumns.MIME_TYPE, jenis);
        v.put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_NOTIFICATIONS + "/Jagaku");
        v.put(MediaStore.Audio.Media.IS_NOTIFICATION, 1);
        v.put(MediaStore.MediaColumns.IS_PENDING, 1);
        Uri tujuan = cr.insert(MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY), v);
        if (tujuan == null) throw new IllegalStateException("gagal menyimpan");
        try (InputStream in = cr.openInputStream(asal); OutputStream out = cr.openOutputStream(tujuan)) {
            byte[] buf = new byte[65536];
            for (int n; (n = in.read(buf)) > 0; ) out.write(buf, 0, n);
        } catch (Exception e) {
            cr.delete(tujuan, null, null);
            throw e;
        }
        ContentValues selesai = new ContentValues();
        selesai.put(MediaStore.MediaColumns.IS_PENDING, 0);
        cr.update(tujuan, selesai, null, null);

        hapus(this);
        NotificationChannel ch = new NotificationChannel(id, "Azan (waktu sholat)", NotificationManager.IMPORTANCE_HIGH);
        ch.setSound(tujuan, new AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build());
        getSystemService(NotificationManager.class).createNotificationChannel(ch);
        Data.prefs(this).edit().putString("azanChannel", id).putString("azanUri", tujuan.toString()).apply();
    }

    /** Kembali ke suara biasa: buang kanal dan salinan file azan. */
    private static void hapus(Context c) {
        String id = Data.prefs(c).getString("azanChannel", null);
        String uri = Data.prefs(c).getString("azanUri", null);
        if (id != null) c.getSystemService(NotificationManager.class).deleteNotificationChannel(id);
        if (uri != null) try { c.getContentResolver().delete(Uri.parse(uri), null, null); } catch (Exception ignored) { }
        Data.prefs(c).edit().remove("azanChannel").remove("azanUri").apply();
    }

    private void coba() {
        String kanal = Notify.prayerChannel(this);
        if (kanal.equals(Notify.CHANNEL)) { pesan("Belum ada file azan. Pilih dulu."); return; }
        Notification n = new Notification.Builder(this, kanal)
                .setSmallIcon(R.drawable.ic_stat)
                .setContentTitle("Tes suara azan")
                .setContentText("Geser notifikasi ini untuk menghentikan.")
                .setAutoCancel(true)
                .build();
        try { getSystemService(NotificationManager.class).notify("tes-azan".hashCode(), n); } catch (SecurityException ignored) { }
    }

    private void pesan(String s) { Toast.makeText(this, s, Toast.LENGTH_LONG).show(); }
}
