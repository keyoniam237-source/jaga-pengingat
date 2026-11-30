package id.jaga.jagaku;

import android.content.Context;
import android.content.SharedPreferences;
import android.graphics.Color;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Calendar;
import java.util.Date;
import java.util.Locale;

/** Data ringkas dari halaman web (jadwal 8 hari ke depan) yang dipakai widget & notifikasi. */
final class Data {
    private Data() { }
    static final String PREFS = "jagaku";

    static SharedPreferences prefs(Context c) { return c.getSharedPreferences(PREFS, Context.MODE_PRIVATE); }

    static void save(Context c, String json) {
        try { new JSONObject(json); } catch (Exception e) { return; }
        prefs(c).edit().putString("snapshot", json).apply();
    }

    static JSONObject load(Context c) {
        String s = prefs(c).getString("snapshot", null);
        if (s == null) return null;
        try { return new JSONObject(s); } catch (Exception e) { return null; }
    }

    static String dayKey(long ms) {
        return new SimpleDateFormat("yyyy-MM-dd", Locale.US).format(new Date(ms));
    }

    static JSONObject day(JSONObject d, long ms) {
        if (d == null) return null;
        String k = dayKey(ms);
        JSONArray days = d.optJSONArray("days");
        if (days == null) return null;
        for (int i = 0; i < days.length(); i++) {
            JSONObject o = days.optJSONObject(i);
            if (o != null && k.equals(o.optString("d"))) return o;
        }
        return null;
    }

    static long addDays(long ms, int n) {
        Calendar c = Calendar.getInstance();
        c.setTimeInMillis(ms);
        c.add(Calendar.DAY_OF_YEAR, n);
        return c.getTimeInMillis();
    }

    static long startOfDay(long ms) {
        Calendar c = Calendar.getInstance();
        c.setTimeInMillis(ms);
        c.set(Calendar.HOUR_OF_DAY, 0); c.set(Calendar.MINUTE, 0); c.set(Calendar.SECOND, 0); c.set(Calendar.MILLISECOND, 0);
        return c.getTimeInMillis();
    }

    static String hm(long ms) { return new SimpleDateFormat("HH:mm", Locale.US).format(new Date(ms)); }

    static int color(String hex, int fallback) {
        try { return Color.parseColor(hex); } catch (Exception e) { return fallback; }
    }

    /** {nama, waktu} sholat berikutnya, dan waktu sholat sebelumnya */
    static final class Next { String name; long t; long prev; boolean today; int index = -1; }

    static Next nextPrayer(JSONObject d, long now) {
        long prevT = 0;
        for (int off = -1; off <= 1; off++) {
            JSONObject dy = day(d, addDays(now, off));
            if (dy == null) continue;
            JSONArray pr = dy.optJSONArray("pr");
            if (pr == null) continue;
            for (int i = 0; i < pr.length(); i++) {
                JSONObject p = pr.optJSONObject(i);
                long t = p.optLong("t");
                if (t <= now) { prevT = Math.max(prevT, t); continue; }
                Next n = new Next();
                n.name = p.optString("n"); n.t = t; n.prev = prevT > 0 ? prevT : t - 6 * 3600_000L;
                n.today = off == 0; n.index = i;
                return n;
            }
        }
        return null;
    }

    /** 0 = sebelum Subuh ... 5 = setelah Isya */
    static int period(JSONObject d, long now) {
        JSONObject dy = day(d, now);
        if (dy == null) return 0;
        JSONArray pr = dy.optJSONArray("pr");
        if (pr == null) return 0;
        int n = 0;
        for (int i = 0; i < pr.length(); i++) if (pr.optJSONObject(i).optLong("t") <= now) n++;
        return n;
    }
}
