package id.jaga.jagaku;

import android.Manifest;
import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.Settings;
import android.speech.RecognitionListener;
import android.speech.RecognizerIntent;
import android.speech.SpeechRecognizer;
import android.util.Base64;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import org.json.JSONObject;

import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;

/**
 * Jaga di atas aplikasi lain: jendela tembus pandang berisi bola dan kartu jawaban saja.
 * Halamannya ada di assets/holo, dibuka pada alamat Jagaku supaya memakai akun dan data yang sama.
 */
public class HoloActivity extends Activity implements RecognitionListener {
    static final String DASAR = "https://jagapatner.my.id/pengingat/_holo/";
    static final String SETEL = "id.jaga.jagaku.SETEL";
    /** Bola kecil disembunyikan selama jendela ini tampil */
    static boolean tampil;
    private WebView web;
    private SpeechRecognizer telinga;
    private boolean siap, setel, mendengar, mintaIzin;
    private int tepi;

    @SuppressLint({"SetJavaScriptEnabled", "AddJavascriptInterface"})
    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        Window w = getWindow();
        w.addFlags(WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS);
        w.setStatusBarColor(Color.TRANSPARENT);
        w.setNavigationBarColor(Color.TRANSPARENT);
        w.getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        if (Build.VERSION.SDK_INT >= 29) w.setNavigationBarContrastEnforced(false);
        baca(getIntent());

        web = new WebView(this);
        web.setBackgroundColor(Color.TRANSPARENT);
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        setContentView(web, new ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        web.setOnApplyWindowInsetsListener((v, i) -> {
            tepi = Math.round(i.getSystemWindowInsetBottom() / getResources().getDisplayMetrics().density);
            js("holo.tepi(" + tepi + ")");
            return i;
        });
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setTextZoom(100);
        web.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
                String u = r.getUrl().toString();
                return u.startsWith(DASAR) ? berkas(u.substring(DASAR.length())) : null;
            }
            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) { return true; }   // tidak pernah pindah halaman
        });
        web.addJavascriptInterface(new Jembatan(), "JagaHP");
        web.loadUrl(DASAR + "index.html");
    }

    private void baca(Intent i) {
        setel = i != null && SETEL.equals(i.getAction());
    }

    private WebResourceResponse berkas(String n) {
        String jenis = n.endsWith(".html") ? "text/html" : n.endsWith(".js") ? "text/javascript" : n.endsWith(".woff2") ? "font/woff2" : n.endsWith(".wav") ? "audio/wav" : null;
        if (jenis == null || n.contains("/") || n.contains("..")) return new WebResourceResponse("text/plain", "utf-8", 404, "Tidak ada", null, null);
        try {
            InputStream in = getAssets().open("holo/" + n);
            return new WebResourceResponse(jenis, jenis.startsWith("text") ? "utf-8" : null, in);
        } catch (Exception e) {
            return new WebResourceResponse("text/plain", "utf-8", 404, "Tidak ada", null, null);
        }
    }

    private void js(String s) { if (web != null && siap) web.evaluateJavascript(s, null); }
    private static String kutip(String s) { return JSONObject.quote(s == null ? "" : s); }

    private void mulai() {
        if (!siap) return;
        js("holo.tepi(" + tepi + ")");
        // hanya di versi uji: menjalankan contoh tanpa mikrofon
        String uji = (getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0 && getIntent() != null ? getIntent().getStringExtra("uji") : null;
        if (uji != null) { js(new String(Base64.decode(uji, Base64.DEFAULT), StandardCharsets.UTF_8)); return; }
        if (setel) { setel = false; js("holo.setel()"); }
        else js("holo.buka()");
    }

    @Override protected void onNewIntent(Intent i) { super.onNewIntent(i); setIntent(i); baca(i); mulai(); }

    @Override
    protected void onResume() {
        super.onResume();
        tampil = true;
        BolaService.perbarui(this);
        if (web != null) web.onResume();
    }

    @Override
    protected void onPause() {
        super.onPause();
        tampil = false;
        if (!mintaIzin) henti();
        BolaService.perbarui(this);
    }

    @Override
    protected void onStop() {
        super.onStop();
        // pindah ke aplikasi lain = selesai; jangan tertinggal di belakang
        if (!mintaIzin && !isChangingConfigurations()) finish();
    }

    @Override
    protected void onDestroy() {
        henti();
        if (telinga != null) { telinga.destroy(); telinga = null; }
        if (web != null) { web.removeJavascriptInterface("JagaHP"); web.destroy(); web = null; }
        super.onDestroy();
    }

    @Override public void onBackPressed() { if (siap) js("holo.kembali()"); else finish(); }
    @Override public void finish() { super.finish(); overridePendingTransition(0, android.R.anim.fade_out); }

    // ---------------- mendengar ----------------
    private void dengar() {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            mintaIzin = true;
            requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, 7);
            return;
        }
        if (!SpeechRecognizer.isRecognitionAvailable(this)) { js("holo.galat('tiada')"); return; }
        if (telinga == null) { telinga = SpeechRecognizer.createSpeechRecognizer(this); telinga.setRecognitionListener(this); }
        else telinga.cancel();
        Intent i = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE, "id-ID")
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "id-ID")
                .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                .putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
                .putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, getPackageName());
        mendengar = true;
        try { telinga.startListening(i); } catch (Exception e) { mendengar = false; js("holo.galat('lain')"); }
    }

    private void henti() { mendengar = false; if (telinga != null) telinga.cancel(); }

    @Override
    public void onRequestPermissionsResult(int kode, String[] p, int[] h) {
        mintaIzin = false;
        if (kode != 7) return;
        if (h.length > 0 && h[0] == PackageManager.PERMISSION_GRANTED) dengar(); else js("holo.galat('izin')");
    }

    @Override public void onReadyForSpeech(Bundle b) { js("holo.siap()"); }
    @Override public void onBeginningOfSpeech() { }
    @Override public void onRmsChanged(float db) { js("holo.level(" + Math.max(0f, Math.min(1f, (db + 1f) / 11f)) + ")"); }
    @Override public void onBufferReceived(byte[] b) { }
    @Override public void onEndOfSpeech() { }
    @Override public void onEvent(int t, Bundle b) { }

    private static String teks(Bundle b) {
        ArrayList<String> a = b == null ? null : b.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION);
        return a == null || a.isEmpty() || a.get(0) == null ? "" : a.get(0);
    }
    @Override public void onPartialResults(Bundle b) { String t = teks(b); if (mendengar && !t.isEmpty()) js("holo.sebagian(" + kutip(t) + ")"); }
    @Override public void onResults(Bundle b) { if (!mendengar) return; mendengar = false; js("holo.hasil(" + kutip(teks(b)) + ")"); }

    @Override
    public void onError(int e) {
        if (!mendengar) return;
        mendengar = false;
        String k = e == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS ? "izin"
                : e == SpeechRecognizer.ERROR_NO_MATCH || e == SpeechRecognizer.ERROR_SPEECH_TIMEOUT ? "kosong"
                : e == SpeechRecognizer.ERROR_NETWORK || e == SpeechRecognizer.ERROR_NETWORK_TIMEOUT ? "internet" : "lain";
        js("holo.galat('" + k + "')");
    }

    // ---------------- dipanggil dari halaman ----------------
    private final class Jembatan {
        @JavascriptInterface public void siap() { runOnUiThread(() -> { siap = true; mulai(); }); }
        @JavascriptInterface public void dengar() { runOnUiThread(HoloActivity.this::dengar); }
        @JavascriptInterface public void selesai() { runOnUiThread(() -> { if (telinga != null) telinga.stopListening(); }); }
        @JavascriptInterface public void henti() { runOnUiThread(HoloActivity.this::henti); }
        @JavascriptInterface public void tutup() { runOnUiThread(HoloActivity.this::finish); }
        @JavascriptInterface public void bukaJagaku() {
            runOnUiThread(() -> { startActivity(new Intent(HoloActivity.this, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); finish(); });
        }
        @JavascriptInterface public String keadaan() {
            boolean izin = Settings.canDrawOverlays(HoloActivity.this);
            return "{\"bola\":" + (izin && BolaService.nyala(HoloActivity.this)) + ",\"izin\":" + izin + "}";
        }
        @JavascriptInterface public void aturBola(boolean on) {
            runOnUiThread(() -> {
                BolaService.atur(HoloActivity.this, on);
                if (on && !Settings.canDrawOverlays(HoloActivity.this)) {
                    try { startActivity(new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + getPackageName()))); } catch (Exception ignored) { }
                }
            });
        }
    }
}
