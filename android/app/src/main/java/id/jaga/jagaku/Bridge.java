package id.jaga.jagaku;

import android.content.Context;
import android.webkit.JavascriptInterface;

/** Dipanggil dari halaman web: window.JagakuAndroid.update(json) */
public class Bridge {
    private final Context ctx;
    Bridge(Context c) { ctx = c; }

    @JavascriptInterface
    public void update(String json) {
        if (json == null || json.length() > 500_000) return;
        Data.save(ctx, json);
        Widgets.updateAll(ctx);
        Notify.scheduleNext(ctx);
    }

    @JavascriptInterface
    public int version() { return 1; }
}
