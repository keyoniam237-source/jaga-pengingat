package id.jaga.jagaku;

import android.animation.ValueAnimator;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.ServiceInfo;
import android.content.res.Configuration;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.PixelFormat;
import android.graphics.Point;
import android.graphics.RadialGradient;
import android.graphics.Shader;
import android.os.Build;
import android.os.IBinder;
import android.provider.Settings;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewConfiguration;
import android.view.WindowManager;

/** Bola kecil di pinggir layar. Diam dan tidak memakai mikrofon; mikrofon baru menyala setelah bolanya diketuk. */
public class BolaService extends Service {
    private static final String SALURAN = "bola", KUNCI = "bola.nyala", MATI = "id.jaga.jagaku.BOLA_MATI";
    private WindowManager wm;
    private Bola bola;
    private WindowManager.LayoutParams lp;
    private static BolaService aktif;

    static boolean nyala(Context c) { return Data.prefs(c).getBoolean(KUNCI, false); }

    static void atur(Context c, boolean on) {
        Data.prefs(c).edit().putBoolean(KUNCI, on).apply();
        perbarui(c);
    }

    /** Nyalakan atau matikan sesuai pilihan dan izinnya */
    static void perbarui(Context c) {
        Context a = c.getApplicationContext();
        if (nyala(a) && Settings.canDrawOverlays(a)) {
            if (aktif != null) aktif.sesuaikan();
            else try { a.startForegroundService(new Intent(a, BolaService.class)); } catch (Exception ignored) { }
        } else a.stopService(new Intent(a, BolaService.class));
    }

    @Override public IBinder onBind(Intent i) { return null; }

    @Override
    public void onCreate() {
        super.onCreate();
        aktif = this;
        NotificationManager nm = getSystemService(NotificationManager.class);
        NotificationChannel ch = new NotificationChannel(SALURAN, "Bola Jaga di layar", NotificationManager.IMPORTANCE_MIN);
        ch.setShowBadge(false);
        nm.createNotificationChannel(ch);
        PendingIntent buka = PendingIntent.getActivity(this, 41, new Intent(this, HoloActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        PendingIntent mati = PendingIntent.getService(this, 42, new Intent(this, BolaService.class).setAction(MATI), PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Notification n = new Notification.Builder(this, SALURAN).setSmallIcon(R.drawable.ic_stat).setContentTitle("Jaga siap dipanggil")
                .setContentText("Ketuk bola kecil di layar, lalu bicara").setContentIntent(buka).setOngoing(true)
                .addAction(new Notification.Action.Builder(null, "Matikan bola", mati).build()).build();
        if (Build.VERSION.SDK_INT >= 34) startForeground(77, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE); else startForeground(77, n);
        pasang();
    }

    @Override
    public int onStartCommand(Intent i, int f, int id) {
        if (i != null && MATI.equals(i.getAction())) { Data.prefs(this).edit().putBoolean(KUNCI, false).apply(); stopSelf(); return START_NOT_STICKY; }
        if (bola == null) { if (Settings.canDrawOverlays(this)) pasang(); else { stopSelf(); return START_NOT_STICKY; } }
        return START_STICKY;
    }

    @Override
    public void onDestroy() {
        aktif = null;
        if (bola != null) { try { wm.removeView(bola); } catch (Exception ignored) { } bola = null; }
        super.onDestroy();
    }

    @Override public void onConfigurationChanged(Configuration c) { super.onConfigurationChanged(c); if (bola != null) menepi(false); }

    private int dp(float v) { return Math.round(v * getResources().getDisplayMetrics().density); }
    private Point layar() { Point p = new Point(); wm.getDefaultDisplay().getSize(p); return p; }
    private void sesuaikan() { if (bola != null) bola.setVisibility(HoloActivity.tampil ? View.GONE : View.VISIBLE); }

    private void pasang() {
        if (bola != null || !Settings.canDrawOverlays(this)) return;
        wm = (WindowManager) getSystemService(WINDOW_SERVICE);
        SharedPreferences p = Data.prefs(this);
        int u = dp(62);
        lp = new WindowManager.LayoutParams(u, u, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS, PixelFormat.TRANSLUCENT);
        lp.gravity = Gravity.TOP | Gravity.START;
        Point s = layar();
        lp.x = p.getBoolean("bola.kiri", false) ? -dp(10) : s.x - u + dp(10);
        lp.y = Math.max(dp(40), Math.min(s.y - u - dp(40), Math.round(s.y * p.getFloat("bola.y", 0.62f))));
        bola = new Bola(this);
        bola.setContentDescription("Panggil Jaga");
        try { wm.addView(bola, lp); } catch (Exception e) { bola = null; stopSelf(); return; }
        sesuaikan();
    }

    /** Setelah digeser, bola menempel ke sisi terdekat */
    private void menepi(boolean halus) {
        Point s = layar();
        int u = lp.width, y = Math.max(dp(40), Math.min(s.y - u - dp(40), lp.y));
        boolean kiri = lp.x + u / 2 < s.x / 2;
        int tuju = kiri ? -dp(10) : s.x - u + dp(10);
        Data.prefs(this).edit().putBoolean("bola.kiri", kiri).putFloat("bola.y", y / (float) Math.max(1, s.y)).apply();
        lp.y = y;
        ValueAnimator a = ValueAnimator.ofInt(lp.x, tuju).setDuration(halus ? 220 : 0);
        a.addUpdateListener(v -> { if (bola == null) return; lp.x = (int) v.getAnimatedValue(); try { wm.updateViewLayout(bola, lp); } catch (Exception ignored) { } });
        a.start();
    }

    private void panggil() {
        try { startActivity(new Intent(this, HoloActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_NO_ANIMATION)); } catch (Exception ignored) { }
    }

    private final class Bola extends View {
        private final Paint isi = new Paint(Paint.ANTI_ALIAS_FLAG), garis = new Paint(Paint.ANTI_ALIAS_FLAG);
        private float x0, y0; private int lx, ly; private boolean geser;
        private final int batas = ViewConfiguration.get(getContext()).getScaledTouchSlop();

        Bola(Context c) { super(c); garis.setStyle(Paint.Style.STROKE); garis.setStrokeWidth(dp(1) * 0.8f); }

        @Override
        protected void onSizeChanged(int w, int h, int a, int b) {
            float r = w / 2f;
            isi.setShader(new RadialGradient(r, r, r, new int[]{0xFFEAFBFF, 0xF24FBDE8, 0xC20B3A55, 0x99061622, 0x00061622}, new float[]{0f, .13f, .42f, .74f, 1f}, Shader.TileMode.CLAMP));
        }

        @Override
        protected void onDraw(Canvas c) {
            float r = getWidth() / 2f;
            c.drawCircle(r, r, r, isi);
            for (int i = 0; i < 9; i++) {
                garis.setColor(i % 3 == 0 ? 0xCCB8F0FF : 0x886FD3F5);
                c.save(); c.rotate(i * 20f, r, r);
                c.drawOval(r - r * .66f, r - r * (.40f + .025f * i), r + r * .66f, r + r * (.40f + .025f * i), garis);
                c.restore();
            }
        }

        @Override
        public boolean onTouchEvent(MotionEvent e) {
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_DOWN:
                    x0 = e.getRawX(); y0 = e.getRawY(); lx = lp.x; ly = lp.y; geser = false; animate().scaleX(.88f).scaleY(.88f).setDuration(90); return true;
                case MotionEvent.ACTION_MOVE:
                    float dx = e.getRawX() - x0, dy = e.getRawY() - y0;
                    if (!geser && Math.hypot(dx, dy) > batas) geser = true;
                    if (geser) { lp.x = lx + Math.round(dx); lp.y = ly + Math.round(dy); try { wm.updateViewLayout(this, lp); } catch (Exception ignored) { } }
                    return true;
                case MotionEvent.ACTION_UP:
                    animate().scaleX(1f).scaleY(1f).setDuration(140);
                    if (geser) menepi(true); else performClick();
                    return true;
                case MotionEvent.ACTION_CANCEL:
                    animate().scaleX(1f).scaleY(1f).setDuration(140); if (geser) menepi(true); return true;
            }
            return super.onTouchEvent(e);
        }

        @Override public boolean performClick() { super.performClick(); panggil(); return true; }
    }
}
