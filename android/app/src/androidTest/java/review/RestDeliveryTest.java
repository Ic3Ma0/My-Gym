package review;

import android.app.Activity;
import android.app.Instrumentation;
import android.app.NotificationManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.os.Bundle;
import android.os.ParcelFileDescriptor;
import android.os.SystemClock;
import android.service.notification.StatusBarNotification;
import app.fortyfivelb.forty_five_lb.RestActions;
import app.fortyfivelb.forty_five_lb.WorkoutActions;
import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import org.json.JSONObject;

// Dedicated API 36 emulator only. Enable notifications, sound and vibration,
// allow system startup cooldown to finish and install both debug APKs.
// adb shell am instrument -w app.fortyfivelb.forty_five_lb.test/review.RestDeliveryTest
public final class RestDeliveryTest extends Instrumentation {
    private final Bundle report = new Bundle();
    private Context context;
    private SharedPreferences prefs;
    private boolean passed = true;

    @Override public void onCreate(Bundle args) {
        super.onCreate(args);
        start();
    }

    @Override public void onStart() {
        context = getTargetContext();
        prefs = context.getSharedPreferences("rest", 0);
        try {
            if (prefs.contains("active") || prefs.contains("completed") ||
                    context.getSharedPreferences("workout", 0).contains("lock")) {
                throw new IllegalStateException("Requires clean rest and workout state");
            }
            JSONObject row = new JSONObject().put("exercise", "卧推").put("label", "20 kg × 8")
                .put("kg", 20).put("reps", 8).put("workout", "fixture")
                .put("targetSets", 3).put("limit", 3).put("completed", 1)
                .put("restSeconds", 60).put("anchor", System.currentTimeMillis());
            runOnMainSync(() -> WorkoutActions.Companion.showLock(context, row, true));
            // Match the shortest notification extension. Bursting synthetic
            // alerts every two seconds triggers Android notification cooldown.
            SystemClock.sleep(30_000);
            trial(24, true);
            SystemClock.sleep(30_000);
            trial(24, false);
            SystemClock.sleep(30_000);
            trial(604, true);
            trial(2080, true);
            runOnMainSync(() -> WorkoutActions.Companion.clear(context, true));
        } catch (Exception e) {
            report.putString("error", e.toString());
            passed = false;
        }
        finish(passed ? Activity.RESULT_OK : Activity.RESULT_CANCELED, report);
    }

    private void trial(int delay, boolean resumeFirst) throws IOException {
        String name = delay + (resumeFirst ? "resume" : "alarm");
        // Hold the main looper so we can deterministically choose the winner.
        long start = System.currentTimeMillis();
        runOnMainSync(() -> {
            try {
                long end = System.currentTimeMillis() + 600;
                JSONObject data = new JSONObject().put("seconds", 1).put("start", end - 1000)
                    .put("next", "卧推 · 第 2 组").put("workout", "fixture")
                    .put("source", name).put("exercise", "卧推");
                RestActions.Companion.start(context, data);
                String rev = new JSONObject(prefs.getString("active", "")).getString("revision");
                SystemClock.sleep(Math.max(0, end + delay - System.currentTimeMillis()));
                long late = System.currentTimeMillis() - end;
                if (resumeFirst) RestActions.Companion.render(context);
                RestActions.Companion.expire(context, rev);
                if (!resumeFirst) RestActions.Companion.render(context);
                RestActions.Companion.expire(context, rev);
                boolean done = prefs.contains("completed");
                report.putString(name, "end=" + end + " late=" + late + " done=" + done);
                if (prefs.contains("active") || done != (delay < 2000)) passed = false;
            } catch (Exception e) {
                report.putString(name, e.toString());
                passed = false;
            }
        });
        SystemClock.sleep(1800);
        boolean lock = false, done = false;
        for (StatusBarNotification item : context.getSystemService(NotificationManager.class)
                .getActiveNotifications()) {
            if (item.getId() == 451) lock = true;
            if (item.getId() == 455) {
                done = true;
                report.putString(name + "Group", item.getGroupKey());
                if (item.getOverrideGroupKey() != null) passed = false;
            }
        }
        // A timely alert owns the control. Late expiry restores the standalone card.
        if (lock == done || done != (delay < 2000)) passed = false;
        checkEvents(name, start, delay < 2000 ? 1 : 0);
    }

    // An active card can still be silent. Check actual Android 16 events,
    // including the number of deliveries after both callbacks ran.
    private void checkEvents(String name, long start, int expected) throws IOException {
        int posts = 0, alerts = 0, audible = 0;
        String pkg = context.getPackageName();
        ParcelFileDescriptor fd = getUiAutomation().executeShellCommand(
            "logcat -b events -d -v epoch -s notification_enqueue:I notification_alert:I");
        try (BufferedReader lines = new BufferedReader(new InputStreamReader(
                new ParcelFileDescriptor.AutoCloseInputStream(fd)))) {
            String line;
            while ((line = lines.readLine()) != null) {
                if (!line.contains(pkg)) continue;
                String timestamp = line.trim().split(" ", 2)[0];
                if (Math.round(Double.parseDouble(timestamp) * 1000) < start) continue;
                if (line.contains("notification_enqueue:") && line.contains("," + pkg + ",455,")) posts++;
                if (line.contains("notification_alert:") && line.contains("|" + pkg + "|455|")) {
                    alerts++;
                    if (line.substring(line.indexOf(',')).startsWith(",1,1,")) audible++;
                }
            }
        }
        report.putString(name + "Events", "posted=" + posts + " alerts=" + alerts + " buzzBeep=" + audible);
        if (posts != expected || alerts != expected || audible != expected) passed = false;
    }
}
