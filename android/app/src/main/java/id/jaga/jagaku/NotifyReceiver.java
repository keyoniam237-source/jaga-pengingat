package id.jaga.jagaku;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

public class NotifyReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context c, Intent i) {
        long t = i.getLongExtra("t", 0);
        long now = System.currentTimeMillis();
        // abaikan pengingat yang sangat terlambat (mis. HP mati lama)
        if (now - t < 30 * 60_000L) {
            Notify.show(c, i.getStringExtra("title"), i.getStringExtra("body"), String.valueOf(i.getStringExtra("key")));
        }
        Data.prefs(c).edit().putLong("lastFired", t).apply();
        Notify.scheduleNext(c);
        Widgets.updateAll(c);
    }
}
