package review;

import android.app.Activity;
import android.app.Instrumentation;
import android.app.KeyguardManager;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.SharedPreferences;
import android.os.Build;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import app.fortyfivelb.forty_five_lb.RestActions;
import app.fortyfivelb.forty_five_lb.WorkoutActions;
import java.io.File;
import org.json.JSONObject;

// Dedicated clean emulator with notification permission. Leaves fixture events.
// adb shell am instrument -w app.fortyfivelb.forty_five_lb.test/review.NextSetTest
// For a PIN-locked fixture hiding sensitive content, pass -e hidden true.
public final class NextSetTest extends Instrumentation {
    // Clean API 26+ fixture per case. Pass -e phase fallback|active|completed
    // -e change missing|disabled|allowed|unrelated. For disabled or unrelated,
    // turn off the source or the indicated other channel in Settings within 30s.
    private String phase, change;
    private PendingIntent pending;
    private boolean hidden;
    private final Bundle result = new Bundle();
    private Context context;
    private File inbox;

    @Override public void onCreate(Bundle args) {
        super.onCreate(args);
        hidden = args != null && "true".equals(args.getString("hidden"));
        if (args != null) {
            phase = args.getString("phase");
            change = args.getString("change", "allowed");
        }
        start();
    }

    private JSONObject offer(String name, int done) throws Exception {
        return offer(name, done, null);
    }

    private JSONObject offer(String name, int done, String exerciseId) throws Exception {
        JSONObject row = new JSONObject().put("exerciseId", exerciseId).put("exercise", name).put("workout", "fixture")
            .put("anchor", System.currentTimeMillis()).put("kg", 25).put("reps", 9)
            .put("targetSets", 3).put("limit", 3).put("completed", done).put("restSeconds", 60);
        WorkoutActions.Companion.showLock(context, row, true);
        return row;
    }

    private void tap(JSONObject row, String prefix, int count) throws Exception {
        Intent intent = new Intent("log", Uri.parse("fit45://set/" + prefix + row.getString("token")));
        new WorkoutActions().onReceive(context, intent);
        File[] events = inbox.listFiles((dir, name) -> name.endsWith(".json"));
        if ((events == null ? 0 : events.length) != count) throw new Exception("unexpected event count");
    }

    private void checkIdentity(JSONObject row) throws Exception {
        File file = new File(inbox, row.getString("token") + ".json");
        JSONObject event = new JSONObject(new String(java.nio.file.Files.readAllBytes(file.toPath()),
            java.nio.charset.StandardCharsets.UTF_8));
        if (!event.getString("exercise").equals(row.getString("exercise")) ||
                event.has("exerciseId") != row.has("exerciseId") ||
                !event.optString("exerciseId").equals(row.optString("exerciseId")))
            throw new Exception("Wrong exercise identity: " + event);
    }

    private void prepareChannel() throws Exception {
        if (Build.VERSION.SDK_INT < 26) throw new Exception("Requires notification channels");
        JSONObject row = offer("卧推", 1);
        String path = "";
        if (!phase.equals("fallback")) {
            boolean live = phase.equals("active");
            JSONObject rest = new JSONObject().put("workout", "fixture").put("source", "prior")
                .put("exercise", "卧推").put("seconds", 120).put("next", "")
                .put("start", System.currentTimeMillis() - (live ? 0 : 120050));
            // A running foreground service prevents deletion of its channel.
            if (live && change.equals("missing")) rest.put("paused", 120000);
            RestActions.Companion.start(context, rest);
            String state = context.getSharedPreferences("rest", 0).getString(phase, "");
            path = new JSONObject(state).getString("revision") + "/" + phase + "/";
        }
        Intent intent = new Intent(context, WorkoutActions.class).setAction("log")
            .setData(Uri.parse("fit45://set/" + path + row.getString("token")));
        pending = PendingIntent.getBroadcast(context, 451, intent,
            PendingIntent.FLAG_NO_CREATE | PendingIntent.FLAG_IMMUTABLE);
        if (pending == null) throw new Exception("No existing action");
    }

    private void checkChannel() throws Exception {
        NotificationManager nm = context.getSystemService(NotificationManager.class);
        String source = phase.equals("fallback") ? "training" :
            phase.equals("active") ? "rest" : "rest_finished";
        String other = source.equals("training") ? "rest" : "training";
        SharedPreferences rest = context.getSharedPreferences("rest", 0);
        java.util.Map<String, ?> before = rest.getAll();
        if (nm.getNotificationChannel(source).getImportance() == 0) throw new Exception("Already off");
        if (change.equals("missing")) {
            nm.deleteNotificationChannel(source);
            if (nm.getNotificationChannel(source) != null) throw new Exception("Still present");
        } else if (change.equals("disabled") || change.equals("unrelated")) {
            String target = change.equals("disabled") ? source : other;
            if (nm.getNotificationChannel(target) == null) nm.createNotificationChannel(
                new android.app.NotificationChannel(target, target, NotificationManager.IMPORTANCE_LOW));
            for (int i = 0; i < 150 && nm.getNotificationChannel(target).getImportance() != 0; i++)
                Thread.sleep(200);
            if (nm.getNotificationChannel(target).getImportance() != 0) throw new Exception("Still on");
        } else if (!change.equals("allowed")) throw new Exception("Unknown change");
        Thread.sleep(600);
        pending.send();
        pending.send();
        Thread.sleep(1000);
        File[] events = inbox.listFiles((dir, name) -> name.endsWith(".json"));
        int count = events == null ? 0 : events.length;
        boolean blocked = change.equals("missing") || change.equals("disabled");
        boolean unchanged = before.equals(rest.getAll());
        result.putString("channel", source + " " + change + " count=" + count + " unchanged=" + unchanged);
        if (count != (blocked ? 0 : 1) || unchanged != blocked)
            throw new Exception("Unexpected write or timer transition");
        if (!blocked && !events[0].getName().equals(
                new JSONObject(rest.getString("active", "")).getString("source") + ".json"))
            throw new Exception("Timer source mismatch");
    }

    @Override public void onStart() {
        context = getTargetContext();
        inbox = new File(context.getFilesDir(), "lock-sets");
        runOnMainSync(() -> {
            try {
                if (inbox.exists() || new File(context.getFilesDir(), "training-sets-v1.json").exists() ||
                    context.getSharedPreferences("workout", 0).contains("lock") ||
                    !context.getSharedPreferences("rest", 0).getAll().isEmpty()) {
                    throw new Exception("Requires empty emulator fixture");
                }
                if (phase != null) {
                    prepareChannel();
                    return;
                }
                if (hidden) {
                    if (!context.getSystemService(KeyguardManager.class).isDeviceLocked())
                        throw new Exception("Requires locked device");
                    JSONObject row = offer("卧推", 1);
                    if (!context.getSharedPreferences("workout", 0).contains("lock"))
                        throw new Exception("Requires valid snapshot");
                    tap(row, "", 0);
                    JSONObject rest = new JSONObject().put("workout", "fixture")
                        .put("exercise", "卧推").put("source", "sample").put("next", "")
                        .put("seconds", 60).put("start", System.currentTimeMillis());
                    RestActions.Companion.start(context, rest);
                    String revision = new JSONObject(context.getSharedPreferences("rest", 0)
                        .getString("active", "")).getString("revision");
                    tap(row, revision + "/active/", 0);
                    WorkoutActions.Companion.clear(context, true);
                    result.putString("checks", "locked fallback and live broadcasts rejected");
                    return;
                }
                JSONObject previous = offer("卧推", 1);
                JSONObject current = offer("深蹲", 1);
                tap(previous, "", 0);
                tap(current, "expired/active/", 0);
                WorkoutActions.Companion.clear(context, true);
                tap(current, "", 0);
                JSONObject finished = offer("卧推", 1);
                RestActions.Companion.sync(context, new JSONObject().put("workout", "fixture").put("finished", true));
                tap(finished, "", 0);
                tap(offer("卧推", 3), "", 0);
                JSONObject expired = offer("卧推", 1);
                expired.put("anchor", System.currentTimeMillis() - 43200001L);
                WorkoutActions.Companion.showLock(context, expired, true);
                tap(expired, "", 0);
                JSONObject winner = offer("暂停杠铃深蹲（内置）", 1, "builtin.058");
                tap(winner, "", 1);
                tap(winner, "", 1);
                JSONObject next = new JSONObject(context.getSharedPreferences("workout", 0).getString("lock", ""));
                if (next.getInt("completed") != 2 || next.getString("token").equals(winner.getString("token")))
                    throw new Exception("snapshot did not advance");
                checkIdentity(winner);
                if (!"builtin.058".equals(next.getString("exerciseId")))
                    throw new Exception("Lost identity on rotation");
                JSONObject custom = offer("暂停杠铃深蹲", 1);
                tap(next, "", 1);
                tap(custom, "", 2);
                checkIdentity(custom);
                WorkoutActions.Companion.clear(context, true);
                tap(custom, "", 2);
                result.putString("checks", "switch, stale revision, foreground, finish, goal, expiry, replay, rotation, optional exerciseId");
            } catch (Exception e) {
                result.putString("error", e.toString());
            }
        });
        if (pending != null) {
            try { checkChannel(); }
            catch (Exception e) { result.putString("error", e.toString()); }
        }
        finish(result.containsKey("error") ? Activity.RESULT_CANCELED : Activity.RESULT_OK, result);
    }
}
