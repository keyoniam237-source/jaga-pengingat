package id.jaga.jagaku;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.os.Build;

import org.json.JSONArray;
import org.json.JSONObject;

/** Pengingat langsung dari HP: sholat, pelajaran mulai/selesai, dan jadwal. */
final class Notify {
    private Notify() { }
    static final String CHANNEL = "pengingat";

    static void channel(Context c) {
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if (nm.getNotificationChannel(CHANNEL) != null) return;
        NotificationChannel ch = new NotificationChannel(CHANNEL, "Pengingat Jagaku", NotificationManager.IMPORTANCE_HIGH);
        ch.setDescription("Waktu sholat, pelajaran, dan jadwal");
        nm.createNotificationChannel(ch);
    }

    /** Kanal khusus azan kalau pemilik HP sudah memilih filenya; kalau belum, kanal biasa. */
    static String prayerChannel(Context c) {
        String id = Data.prefs(c).getString("azanChannel", null);
        if (id != null && c.getSystemService(NotificationManager.class).getNotificationChannel(id) != null) return id;
        return CHANNEL;
    }

    static final class Ev { long t; String key, title, body; }

    /** Event berikutnya setelah 'after' */
    static Ev next(JSONObject d, long after) {
        Ev best = null;
        JSONArray days = d.optJSONArray("days");
        if (days == null) return null;
        String city = d.optString("city", ""), zone = d.optString("zone", ""), who = d.optString("name", "").trim();
        for (int i = 0; i < days.length(); i++) {
            JSONObject dy = days.optJSONObject(i);
            JSONArray pr = dy.optJSONArray("pr");
            if (pr != null && d.optBoolean("prayerOn", true)) for (int k = 0; k < pr.length(); k++) {
                JSONObject p = pr.optJSONObject(k);
                long t = p.optLong("t");
                if (t > after && (best == null || t < best.t)) {
                    best = ev(t, "p" + t, "Waktunya Sholat " + p.optString("n"),
                            Data.hm(t) + " " + zone + " · " + city + " · Yuk sholat " + p.optString("n") + " dulu" + (who.isEmpty() ? "" : ", " + who));
                }
            }
            JSONArray les = dy.optJSONArray("les");
            if (les != null) for (int k = 0; k < les.length(); k++) {
                JSONObject l = les.optJSONObject(k);
                if (!l.optBoolean("push", true)) continue;
                String s = l.optString("s"), g = l.optString("g");
                boolean w = l.optBoolean("w");
                long a = l.optLong("a"), b = l.optLong("b") + 60_000;
                if (a > after && (best == null || a < best.t))
                    best = w ? ev(a, "la" + a + s, s + " dimulai", g.isEmpty() ? "Fokus ke kegiatan ini." : "Bersama " + g + ".")
                             : ev(a, "la" + a + s, s + " dimulai · fokus ya", "Simpan HP dulu dan dengarkan " + (g.isEmpty() ? "guru" : g) + ".");
                if (b > after && (best == null || b < best.t))
                    best = ev(b, "lb" + b + s, s + " selesai", w ? "Ada tugas lanjutan atau follow-up" + (g.isEmpty() ? "" : " dari " + g) + "? Catat di Jagaku supaya tidak lupa."
                             : "Ada PR, tugas, atau latihan dari " + (g.isEmpty() ? "guru" : g) + "? Catat di Jagaku supaya tidak lupa.");
            }
            JSONArray ag = dy.optJSONArray("ag");
            if (ag != null) for (int k = 0; k < ag.length(); k++) {
                JSONObject a = ag.optJSONObject(k);
                long t = a.optLong("t");
                if (t > after && (best == null || t < best.t)) best = ev(t, "a" + t + a.optString("ti"), a.optString("ti"), a.optString("de"));
            }
        }
        return best;
    }

    private static Ev ev(long t, String key, String title, String body) {
        Ev e = new Ev(); e.t = t; e.key = key; e.title = title; e.body = body; return e;
    }

    static void scheduleNext(Context c) {
        JSONObject d = Data.load(c);
        if (d == null) return;
        long last = Data.prefs(c).getLong("lastFired", 0);
        long now = System.currentTimeMillis();
        Ev e = next(d, Math.max(last, now - 1));
        if (e == null) return;
        Intent i = new Intent(c, NotifyReceiver.class)
                .putExtra("t", e.t).putExtra("title", e.title).putExtra("body", e.body).putExtra("key", e.key);
        PendingIntent pi = PendingIntent.getBroadcast(c, 20, i, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        boolean exact = Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms();
        if (exact) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.t, pi);
        else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.t, pi);
    }

    static void show(Context c, String title, String body, String key) {
        channel(c);
        Intent open = new Intent(c, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        PendingIntent pi = PendingIntent.getActivity(c, 30, open, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Notification n = new Notification.Builder(c, key.startsWith("p") ? prayerChannel(c) : CHANNEL)
                .setSmallIcon(R.drawable.ic_stat)
                .setColor(0xFF1F3A6B)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(new Notification.BigTextStyle().bigText(body))
                .setContentIntent(pi)
                .setAutoCancel(true)
                .build();
        try { c.getSystemService(NotificationManager.class).notify(key.hashCode(), n); } catch (SecurityException ignored) { }
    }
}
