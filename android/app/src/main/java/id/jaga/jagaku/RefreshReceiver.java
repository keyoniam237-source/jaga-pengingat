package id.jaga.jagaku;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** Menyegarkan widget pada waktu penting & setelah HP dinyalakan / jam diubah. */
public class RefreshReceiver extends BroadcastReceiver {
    static final String ACTION = "id.jaga.jagaku.REFRESH";
    @Override
    public void onReceive(Context c, Intent i) {
        Widgets.updateAll(c);
        Notify.scheduleNext(c);
        BolaService.perbarui(c);
    }
}
