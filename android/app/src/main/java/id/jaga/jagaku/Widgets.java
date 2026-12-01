package id.jaga.jagaku;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.os.SystemClock;
import android.view.View;
import android.widget.RemoteViews;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** Menggambar widget waktu sholat & widget hari ini. */
final class Widgets {
    private Widgets() { }

    static final int WHITE = 0xFFFFFFFF, DIM = 0xB8FFFFFF, FAINT = 0x80FFFFFF, RED = 0xFFFF9E8C;

    /** latar, ikon, warna aksen menurut bagian hari */
    static int bg(int period) {
        switch (period) {
            case 1: return R.drawable.bg_pagi;
            case 2: return R.drawable.bg_siang;
            case 3: return R.drawable.bg_sore;
            case 4: return R.drawable.bg_senja;
            default: return R.drawable.bg_malam;
        }
    }
    static int icon(int period) {
        switch (period) {
            case 1: return R.drawable.ic_pagi;
            case 2: return R.drawable.ic_siang;
            case 3: return R.drawable.ic_sore;
            case 4: return R.drawable.ic_senja;
            default: return R.drawable.ic_malam;
        }
    }
    static int accent(int period) { return period == 0 || period == 5 ? 0xFFF5C96A : 0xFFFFE08A; }

    static PendingIntent openApp(Context c) {
        Intent i = new Intent(c, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        return PendingIntent.getActivity(c, 0, i, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }

    static void updateAll(Context c) {
        AppWidgetManager m = AppWidgetManager.getInstance(c);
        int[] p = m.getAppWidgetIds(new ComponentName(c, PrayerWidget.class));
        if (p.length > 0) { RemoteViews v = prayer(c); for (int id : p) m.updateAppWidget(id, v); }
        int[] t = m.getAppWidgetIds(new ComponentName(c, TodayWidget.class));
        if (t.length > 0) { RemoteViews v = today(c); for (int id : t) m.updateAppWidget(id, v); }
        scheduleRefresh(c);
    }

    // ---------------- widget waktu sholat ----------------
    static final int[] CELL = {R.id.cell0, R.id.cell1, R.id.cell2, R.id.cell3, R.id.cell4};
    static final int[] CN = {R.id.n0, R.id.n1, R.id.n2, R.id.n3, R.id.n4};
    static final int[] CT = {R.id.t0, R.id.t1, R.id.t2, R.id.t3, R.id.t4};

    static RemoteViews prayer(Context c) {
        RemoteViews v = new RemoteViews(c.getPackageName(), R.layout.widget_prayer);
        v.setOnClickPendingIntent(R.id.root, openApp(c));
        JSONObject d = Data.load(c);
        long now = System.currentTimeMillis();
        int period = d == null ? 2 : Data.period(d, now);
        int acc = accent(period);
        v.setInt(R.id.root, "setBackgroundResource", bg(period));
        v.setImageViewResource(R.id.period_icon, icon(period));
        Data.Next n = d == null ? null : Data.nextPrayer(d, now);
        if (d == null || n == null || !d.optBoolean("prayerOn", true)) {
            v.setTextViewText(R.id.city, d == null ? "Jagaku" : d.optString("city"));
            v.setTextViewText(R.id.next_name, d == null ? "Buka Jagaku" : "Waktu sholat");
            v.setTextColor(R.id.next_name, acc);
            v.setViewVisibility(R.id.countdown, View.GONE);
            v.setViewVisibility(R.id.progress, View.GONE);
            v.setTextViewText(R.id.at_time, d == null ? "Masuk akun untuk mengisi widget ini" : "Buka Jagaku untuk memperbarui jadwal");
            v.setViewVisibility(R.id.cells, View.GONE);
            return v;
        }
        v.setTextViewText(R.id.city, d.optString("city", ""));
        v.setTextViewText(R.id.next_name, n.name);
        v.setTextColor(R.id.next_name, acc);
        v.setViewVisibility(R.id.countdown, View.VISIBLE);
        v.setChronometer(R.id.countdown, SystemClock.elapsedRealtime() + (n.t - now), null, true);
        v.setChronometerCountDown(R.id.countdown, true);
        v.setTextViewText(R.id.at_time, "pukul " + Data.hm(n.t) + " " + d.optString("zone", ""));
        double frac = Math.max(0, Math.min(1, (now - n.prev) / (double) Math.max(1, n.t - n.prev)));
        v.setViewVisibility(R.id.progress, View.VISIBLE);
        v.setProgressBar(R.id.progress, 1000, (int) (frac * 1000), false);

        JSONObject today = Data.day(d, now);
        JSONArray pr = today == null ? null : today.optJSONArray("pr");
        if (pr == null || pr.length() < 5) { v.setViewVisibility(R.id.cells, View.GONE); return v; }
        v.setViewVisibility(R.id.cells, View.VISIBLE);
        for (int i = 0; i < 5; i++) {
            JSONObject p = pr.optJSONObject(i);
            long t = p.optLong("t");
            String nm = p.optString("n");
            boolean next = n.today && n.index == i;
            v.setTextViewText(CN[i], "Maghrib".equals(nm) ? "Magrib" : nm);
            v.setTextViewText(CT[i], Data.hm(t));
            int col = next ? 0xD9000000 : (t <= now ? FAINT : WHITE);
            v.setTextColor(CN[i], col);
            v.setTextColor(CT[i], col);
            v.setInt(CELL[i], "setBackgroundResource", next ? (period == 0 || period == 5 ? R.drawable.pill_gold : R.drawable.pill_yellow) : 0);
        }
        return v;
    }

    // ---------------- widget hari ini ----------------
    static final int[] AG = {R.id.ag1, R.id.ag2, R.id.ag3};
    static final int[] TASK = {R.id.task1, R.id.task2, R.id.task3};
    static final int[] TBAR = {R.id.bar1, R.id.bar2, R.id.bar3};
    static final int[] TS = {R.id.ts1, R.id.ts2, R.id.ts3};
    static final int[] TD = {R.id.td1, R.id.td2, R.id.td3};
    static final int[] TT = {R.id.tt1, R.id.tt2, R.id.tt3};

    static RemoteViews today(Context c) {
        RemoteViews v = new RemoteViews(c.getPackageName(), R.layout.widget_today);
        v.setOnClickPendingIntent(R.id.root, openApp(c));
        JSONObject d = Data.load(c);
        long now = System.currentTimeMillis();
        int period = d == null ? 2 : Data.period(d, now);
        int acc = accent(period);
        v.setInt(R.id.root, "setBackgroundResource", bg(period));
        v.setImageViewResource(R.id.period_icon, icon(period));
        v.setTextViewText(R.id.day_label, new SimpleDateFormat("EEEE d MMM", new Locale("id", "ID")).format(new Date(now)).toUpperCase(new Locale("id", "ID")));
        v.setTextColor(R.id.day_label, acc);

        // pelajaran: sedang berlangsung / berikutnya / besok pertama
        JSONObject lesson = null; String kind = "";
        boolean live = false;
        JSONObject td = d == null ? null : Data.day(d, now);
        JSONArray les = td == null ? null : td.optJSONArray("les");
        if (les != null) for (int i = 0; i < les.length(); i++) {
            JSONObject l = les.optJSONObject(i);
            boolean w = l.optBoolean("w");
            if (l.optLong("a") <= now && now < l.optLong("b")) { lesson = l; live = true; kind = w ? "Sedang berlangsung" : "Sedang belajar"; break; }
            if (l.optLong("a") > now) { lesson = l; kind = w ? "Kegiatan berikutnya" : "Pelajaran berikutnya"; break; }
        }
        if (lesson == null && d != null) {
            JSONObject tm = Data.day(d, Data.addDays(now, 1));
            JSONArray tl = tm == null ? null : tm.optJSONArray("les");
            if (tl != null && tl.length() > 0) { lesson = tl.optJSONObject(0); kind = lesson.optBoolean("w") ? "Besok, kegiatan pertama" : "Besok, pelajaran pertama"; }
        }
        if (lesson != null) {
            v.setViewVisibility(R.id.lesson_box, View.VISIBLE);
            v.setTextViewText(R.id.lesson_kind, (live ? "● " : "") + kind);
            v.setTextViewText(R.id.lesson_subject, lesson.optString("s"));
            String teacher = lesson.optString("g");
            String when = live ? "s/d " + Data.hm(lesson.optLong("b")) : Data.hm(lesson.optLong("a"));
            v.setTextViewText(R.id.lesson_sub, teacher.isEmpty() ? when : when + " · " + teacher);
            if (live) {
                v.setInt(R.id.lesson_bg, "setColorFilter", Data.color(lesson.optString("c"), 0xFF2E7D50));
                v.setInt(R.id.lesson_bg, "setImageAlpha", 255);
                long a = lesson.optLong("a"), b = lesson.optLong("b");
                v.setViewVisibility(R.id.lesson_progress, View.VISIBLE);
                v.setProgressBar(R.id.lesson_progress, 1000, (int) (1000 * Math.max(0, Math.min(1, (now - a) / (double) Math.max(1, b - a)))), false);
            } else {
                v.setInt(R.id.lesson_bg, "setColorFilter", 0xFF000000);
                v.setInt(R.id.lesson_bg, "setImageAlpha", 60);
                v.setViewVisibility(R.id.lesson_progress, View.GONE);
            }
        } else {
            v.setViewVisibility(R.id.lesson_box, View.GONE);
        }

        // jadwal berikutnya hari ini (bukan sholat / pelajaran)
        JSONArray ag = td == null ? null : td.optJSONArray("ag");
        int shown = 0, max = lesson == null ? 3 : 2;
        if (ag != null) for (int i = 0; i < ag.length() && shown < max; i++) {
            JSONObject a = ag.optJSONObject(i);
            if (a.optLong("t") <= now) continue;
            v.setViewVisibility(AG[shown], View.VISIBLE);
            v.setTextViewText(AG[shown], Data.hm(a.optLong("t")) + "   " + a.optString("ti"));
            shown++;
        }
        for (int i = shown; i < 3; i++) v.setViewVisibility(AG[i], View.GONE);
        v.setViewVisibility(R.id.ag_empty, (shown == 0 && lesson == null) ? View.VISIBLE : View.GONE);
        if (d == null) v.setTextViewText(R.id.ag_empty, "Buka Jagaku lalu masuk akun");

        // tugas
        JSONArray hw = d == null ? null : d.optJSONArray("hw");
        int count = hw == null ? 0 : hw.length();
        boolean anyExam = false;
        for (int i = 0; i < count; i++) if (hw.optJSONObject(i).optBoolean("uj")) anyExam = true;
        v.setImageViewResource(R.id.mascot, count == 0 ? R.drawable.maskot_selesai : (anyExam ? R.drawable.maskot_ujian : R.drawable.maskot_pr));
        v.setTextViewText(R.id.task_count, count == 0 ? "Tugas beres!" : count + " tugas");
        v.setViewVisibility(R.id.done_msg, count == 0 ? View.VISIBLE : View.GONE);
        long todayStart = Data.startOfDay(now);
        for (int i = 0; i < 3; i++) {
            if (i >= count) { v.setViewVisibility(TASK[i], View.GONE); continue; }
            JSONObject h = hw.optJSONObject(i);
            v.setViewVisibility(TASK[i], View.VISIBLE);
            v.setInt(TBAR[i], "setColorFilter", Data.color(h.optString("c"), 0xFF4A5A70));
            v.setTextViewText(TS[i], h.optString("s"));
            String ti = h.optString("ti");
            String kl = (h.optBoolean("prio") ? "Penting · " : "") + h.optString("k");
            v.setTextViewText(TT[i], ti.isEmpty() ? kl : kl + " · " + ti);
            String due = h.optString("due");
            String label = ""; int col = DIM;
            if (!due.isEmpty()) {
                try {
                    long dd = new SimpleDateFormat("yyyy-MM-dd", Locale.US).parse(due).getTime();
                    int diff = (int) Math.round((dd - todayStart) / 86_400_000.0);
                    if (diff < 0) { label = "Lewat"; col = RED; }
                    else if (diff == 0) { label = "Hari ini"; col = RED; }
                    else if (diff == 1) { label = "Besok"; col = RED; }
                    else { label = diff + " hari"; col = diff <= 3 ? acc : DIM; }
                } catch (Exception ignored) { }
            }
            v.setTextViewText(TD[i], label);
            v.setTextColor(TD[i], col);
        }
        return v;
    }

    // ---------------- penyegaran otomatis ----------------
    static void scheduleRefresh(Context c) {
        long now = System.currentTimeMillis();
        long next = now + 15 * 60_000L;
        JSONObject d = Data.load(c);
        long midnight = Data.startOfDay(Data.addDays(now, 1));
        next = Math.min(next, midnight + 5_000);
        if (d != null) {
            Data.Next n = Data.nextPrayer(d, now);
            if (n != null) next = Math.min(next, n.t + 2_000);
            JSONObject td = Data.day(d, now);
            JSONArray les = td == null ? null : td.optJSONArray("les");
            if (les != null) for (int i = 0; i < les.length(); i++) {
                JSONObject l = les.optJSONObject(i);
                for (long t : new long[]{l.optLong("a"), l.optLong("b")}) if (t > now) next = Math.min(next, t + 2_000);
            }
            JSONArray ag = td == null ? null : td.optJSONArray("ag");
            if (ag != null) for (int i = 0; i < ag.length(); i++) {
                long t = ag.optJSONObject(i).optLong("t");
                if (t > now) next = Math.min(next, t + 2_000);
            }
        }
        AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        Intent i = new Intent(c, RefreshReceiver.class).setAction(RefreshReceiver.ACTION);
        PendingIntent pi = PendingIntent.getBroadcast(c, 10, i, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        am.set(AlarmManager.RTC, Math.max(now + 30_000, next), pi);
    }
}
