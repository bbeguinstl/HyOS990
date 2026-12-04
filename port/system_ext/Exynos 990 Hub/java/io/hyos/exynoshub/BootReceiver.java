package io.hyos.exynoshub;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.SystemClock;
import android.provider.Settings;
import java.text.DateFormat;
import java.util.Date;

public final class BootReceiver extends BroadcastReceiver {
    @Override public void onReceive(Context context, Intent intent) {
        if (!Intent.ACTION_BOOT_COMPLETED.equals(intent.getAction())) return;
        SharedPreferences history = context.getSharedPreferences("boot_history", Context.MODE_PRIVATE);
        long uptime = SystemClock.elapsedRealtime();
        long kernelEpoch = System.currentTimeMillis() - uptime;
        long previousEpoch = history.getLong("kernel_epoch", 0L);
        boolean kernelContinued = previousEpoch != 0 && Math.abs(previousEpoch - kernelEpoch) < 15000;
        int bootCount = Settings.Global.getInt(context.getContentResolver(), Settings.Global.BOOT_COUNT, -1);
        String entry = DateFormat.getDateTimeInstance(DateFormat.MEDIUM, DateFormat.SHORT).format(new Date())
                + " · count " + bootCount + " · uptime " + uptime / 1000 + " s"
                + (kernelContinued ? " · kernel boot time appears unchanged" : "");
        String[] previous = history.getString("entries", "").split("\n", 10);
        StringBuilder entries = new StringBuilder(entry);
        for (int i = 0; i < Math.min(8, previous.length); i++) if (!previous[i].isEmpty()) entries.append('\n').append(previous[i]);
        history.edit().putLong("kernel_epoch", kernelEpoch).putString("entries", entries.toString()).apply();
    }
}
