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
        int[] f = m.getAppWidgetIds(new ComponentName(c, FullWidget.class));
        if (f.length > 0) { RemoteViews v = full(c); for (int id : f) m.updateAppWidget(id, v); }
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

    // ---------------- widget lengkap (Mr Jaga) ----------------
    static final int[] FAG = {R.id.ag1, R.id.ag2};
    static final int[] FTK = {R.id.tk1, R.id.tk2, R.id.tk3};
    static final int[] FTD = {R.id.td1, R.id.td2, R.id.td3};

    static String greet(long now) {
        java.util.Calendar cal = java.util.Calendar.getInstance(); cal.setTimeInMillis(now);
        int h = cal.get(java.util.Calendar.HOUR_OF_DAY);
        return h < 11 ? "Selamat pagi" : h < 15 ? "Selamat siang" : h < 18 ? "Selamat sore" : "Selamat malam";
    }

    static RemoteViews full(Context c) {
        RemoteViews v = new RemoteViews(c.getPackageName(), R.layout.widget_full);
        v.setOnClickPendingIntent(R.id.root, openApp(c));
        JSONObject d = Data.load(c);
        long now = System.currentTimeMillis();
        int period = d == null ? 2 : Data.period(d, now);
        int acc = accent(period);
        Locale id = new Locale("id", "ID");
        v.setInt(R.id.root, "setBackgroundResource", bg(period));
        v.setImageViewResource(R.id.period_icon, icon(period));
        String name = d == null ? "" : d.optString("name", "").trim();
        if (name.contains(" ")) name = name.substring(0, name.indexOf(' '));
        v.setTextViewText(R.id.greet, greet(now) + (name.isEmpty() ? "" : ", " + name));
        String city = d == null ? "" : d.optString("city", "");
        v.setTextViewText(R.id.day_label, new SimpleDateFormat("EEEE, d MMMM", id).format(new Date(now)) + (city.isEmpty() ? "" : " · " + city));
        if (d == null) {
            v.setTextViewText(R.id.summary, "Buka Jagaku lalu masuk akun");
            v.setViewVisibility(R.id.countdown, View.GONE); v.setViewVisibility(R.id.progress, View.GONE); v.setViewVisibility(R.id.cells, View.GONE);
            v.setTextViewText(R.id.next_name, "Jagaku"); v.setTextViewText(R.id.at_time, "");
            v.setViewVisibility(R.id.lesson_box, View.GONE); v.setViewVisibility(R.id.gym_box, View.GONE);
            v.setViewVisibility(R.id.ag_title, View.GONE); v.setViewVisibility(R.id.task_count, View.GONE); v.setViewVisibility(R.id.todo_title, View.GONE);
            return v;
        }
        JSONArray hw = d.optJSONArray("hw");
        int count = hw == null ? 0 : hw.length(), todoN = d.optInt("todo", 0), gw = d.optInt("gw", 0);
        JSONObject bw = d.optJSONObject("bw");
        StringBuilder sum = new StringBuilder(count == 0 ? "Tugas beres" : count + " tugas");
        if (todoN > 0) sum.append(" · ").append(todoN).append(" to-do");
        if (gw > 0) sum.append(" · ").append(gw).append(" sesi gym/7 hari");
        if (bw != null && bw.optDouble("w", 0) > 0) sum.append(" · ").append(String.format(id, "%.1f", bw.optDouble("w")).replace(",0", "")).append(" kg");
        v.setTextViewText(R.id.summary, sum.toString());
        v.setTextColor(R.id.summary, acc);

        // sholat
        Data.Next n = Data.nextPrayer(d, now);
        if (n == null || !d.optBoolean("prayerOn", true)) {
            v.setTextViewText(R.id.next_name, "Waktu sholat"); v.setTextViewText(R.id.at_time, "nonaktif");
            v.setViewVisibility(R.id.countdown, View.GONE); v.setViewVisibility(R.id.progress, View.GONE); v.setViewVisibility(R.id.cells, View.GONE);
        } else {
            v.setTextViewText(R.id.next_name, n.name); v.setTextColor(R.id.next_name, acc);
            v.setTextViewText(R.id.at_time, Data.hm(n.t) + " " + d.optString("zone", ""));
            v.setViewVisibility(R.id.countdown, View.VISIBLE);
            v.setChronometer(R.id.countdown, SystemClock.elapsedRealtime() + (n.t - now), null, true);
            v.setChronometerCountDown(R.id.countdown, true);
            double frac = Math.max(0, Math.min(1, (now - n.prev) / (double) Math.max(1, n.t - n.prev)));
            v.setViewVisibility(R.id.progress, View.VISIBLE);
            v.setProgressBar(R.id.progress, 1000, (int) (frac * 1000), false);
            JSONObject today = Data.day(d, now);
            JSONArray pr = today == null ? null : today.optJSONArray("pr");
            if (pr == null || pr.length() < 5) v.setViewVisibility(R.id.cells, View.GONE);
            else {
                v.setViewVisibility(R.id.cells, View.VISIBLE);
                for (int i = 0; i < 5; i++) {
                    JSONObject p = pr.optJSONObject(i);
                    long t = p.optLong("t"); String nm = p.optString("n");
                    boolean next = n.today && n.index == i;
                    v.setTextViewText(CN[i], "Maghrib".equals(nm) ? "Magrib" : nm);
                    v.setTextViewText(CT[i], Data.hm(t));
                    int col = next ? 0xD9000000 : (t <= now ? FAINT : WHITE);
                    v.setTextColor(CN[i], col); v.setTextColor(CT[i], col);
                    v.setInt(CELL[i], "setBackgroundResource", next ? (period == 0 || period == 5 ? R.drawable.pill_gold : R.drawable.pill_yellow) : 0);
                }
            }
        }

        // kegiatan / pelajaran
        JSONObject td = Data.day(d, now);
        JSONObject lesson = null; String kind = ""; boolean live = false;
        JSONArray les = td == null ? null : td.optJSONArray("les");
        if (les != null) for (int i = 0; i < les.length(); i++) {
            JSONObject l = les.optJSONObject(i); boolean w = l.optBoolean("w");
            if (l.optLong("a") <= now && now < l.optLong("b")) { lesson = l; live = true; kind = w ? "Sedang berlangsung" : "Sedang belajar"; break; }
            if (l.optLong("a") > now) { lesson = l; kind = w ? "Kegiatan berikutnya" : "Pelajaran berikutnya"; break; }
        }
        if (lesson == null) {
            JSONObject tm = Data.day(d, Data.addDays(now, 1));
            JSONArray tl = tm == null ? null : tm.optJSONArray("les");
            if (tl != null && tl.length() > 0) { lesson = tl.optJSONObject(0); kind = lesson.optBoolean("w") ? "Besok, kegiatan pertama" : "Besok, pelajaran pertama"; }
        }
        v.setViewVisibility(R.id.lesson_box, View.VISIBLE);
        if (lesson != null) {
            v.setTextViewText(R.id.lesson_kind, (live ? "● " : "") + kind);
            v.setTextViewText(R.id.lesson_subject, lesson.optString("s"));
            String g = lesson.optString("g"), when = live ? "s/d " + Data.hm(lesson.optLong("b")) : Data.hm(lesson.optLong("a"));
            v.setTextViewText(R.id.lesson_sub, g.isEmpty() ? when : when + " · " + g);
            if (live) {
                v.setInt(R.id.lesson_bg, "setColorFilter", Data.color(lesson.optString("c"), 0xFF2E7D50));
                v.setInt(R.id.lesson_bg, "setImageAlpha", 255);
                long a = lesson.optLong("a"), b = lesson.optLong("b");
                v.setViewVisibility(R.id.lesson_progress, View.VISIBLE);
                v.setProgressBar(R.id.lesson_progress, 1000, (int) (1000 * Math.max(0, Math.min(1, (now - a) / (double) Math.max(1, b - a)))), false);
            } else {
                v.setInt(R.id.lesson_bg, "setColorFilter", 0xFF000000);
                v.setInt(R.id.lesson_bg, "setImageAlpha", 46);
                v.setViewVisibility(R.id.lesson_progress, View.GONE);
            }
        } else {
            v.setTextViewText(R.id.lesson_kind, "Kegiatan");
            v.setTextViewText(R.id.lesson_subject, "Tidak ada jadwal");
            v.setTextViewText(R.id.lesson_sub, "Waktu bebas hari ini");
            v.setInt(R.id.lesson_bg, "setColorFilter", 0xFF000000);
            v.setInt(R.id.lesson_bg, "setImageAlpha", 46);
            v.setViewVisibility(R.id.lesson_progress, View.GONE);
        }

        // gym hari ini
        JSONArray gy = td == null ? null : td.optJSONArray("gy");
        JSONObject g = null;
        if (gy != null) for (int i = 0; i < gy.length(); i++) { JSONObject x = gy.optJSONObject(i); if (!x.optBoolean("done")) { g = x; break; } }
        if (g == null && gy != null && gy.length() > 0) g = gy.optJSONObject(0);
        if (g == null) {
            v.setTextViewText(R.id.gym_kind, "GYM");
            v.setTextViewText(R.id.gym_name, "Hari istirahat");
            v.setTextViewText(R.id.gym_sub, "Pemulihan juga latihan");
        } else {
            boolean done = g.optBoolean("done");
            long gt = g.optLong("t");
            v.setTextViewText(R.id.gym_kind, done ? "GYM SELESAI ✓" : (gt > now ? "GYM " + Data.hm(gt) : "GYM HARI INI"));
            v.setTextViewText(R.id.gym_name, g.optString("n") + (g.optInt("c") > 0 ? " · " + g.optInt("c") + " gerakan" : ""));
            v.setTextViewText(R.id.gym_sub, done && g.optInt("vol") > 0 ? "Volume " + g.optInt("vol") + " kg" : g.optString("ex"));
        }

        // agenda
        JSONArray ag = td == null ? null : td.optJSONArray("ag");
        int shown = 0;
        if (ag != null) for (int i = 0; i < ag.length() && shown < 2; i++) {
            JSONObject a = ag.optJSONObject(i);
            if (a.optLong("t") <= now || a.optString("ti").startsWith("Gym · ")) continue;
            v.setViewVisibility(FAG[shown], View.VISIBLE);
            v.setTextViewText(FAG[shown], Data.hm(a.optLong("t")) + "   " + a.optString("ti"));
            shown++;
        }
        for (int i = shown; i < 2; i++) v.setViewVisibility(FAG[i], View.GONE);
        v.setViewVisibility(R.id.ag_empty, shown == 0 ? View.VISIBLE : View.GONE);
        v.setTextColor(R.id.ag_title, acc);

        // tugas
        v.setViewVisibility(R.id.task_count, View.VISIBLE);
        v.setTextViewText(R.id.task_count, count == 0 ? "TUGAS · beres!" : "TUGAS (" + count + ")");
        v.setTextColor(R.id.task_count, acc);
        long todayStart = Data.startOfDay(now);
        for (int i = 0; i < 3; i++) {
            if (i >= count) { v.setViewVisibility(FTK[i], View.GONE); continue; }
            JSONObject h = hw.optJSONObject(i);
            String due = h.optString("due"), label = "";
            if (!due.isEmpty()) {
                try {
                    long dd = new SimpleDateFormat("yyyy-MM-dd", Locale.US).parse(due).getTime();
                    int diff = (int) Math.round((dd - todayStart) / 86_400_000.0);
                    label = diff < 0 ? "lewat" : diff == 0 ? "hari ini" : diff == 1 ? "besok" : diff + " hari";
                } catch (Exception ignored) { }
            }
            v.setViewVisibility(FTK[i], View.VISIBLE);
            v.setTextViewText(FTK[i], "● " + (h.optBoolean("prio") ? "! " : "") + h.optString("s") + (label.isEmpty() ? "" : " · " + label));
            v.setTextColor(FTK[i], label.equals("lewat") || label.equals("hari ini") || label.equals("besok") ? RED : WHITE);
        }

        // to-do
        JSONArray todos = d.optJSONArray("todos");
        v.setViewVisibility(R.id.todo_title, View.VISIBLE);
        v.setTextViewText(R.id.todo_title, todoN == 0 ? "TO-DO · beres!" : "TO-DO (" + todoN + ")");
        for (int i = 0; i < 3; i++) {
            if (todos == null || i >= todos.length()) { v.setViewVisibility(FTD[i], View.GONE); continue; }
            v.setViewVisibility(FTD[i], View.VISIBLE);
            v.setTextViewText(FTD[i], "○ " + todos.optString(i));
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
            JSONArray gy = td == null ? null : td.optJSONArray("gy");
            if (gy != null) for (int i = 0; i < gy.length(); i++) { long t = gy.optJSONObject(i).optLong("t"); if (t > now) next = Math.min(next, t + 2_000); }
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
