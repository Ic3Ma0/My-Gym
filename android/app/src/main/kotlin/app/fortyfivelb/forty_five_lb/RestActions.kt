package app.fortyfivelb.forty_five_lb

import android.app.*
import android.content.*
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import org.json.JSONObject
import java.util.UUID

/** All transitions run on the main looper, including cold notification actions. */
class RestActions : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val state = current(context) ?: return
        if (intent.data?.lastPathSegment != state.getString("revision")) return
        control(context, state, intent.action ?: return)
        changed?.invoke()
    }

    companion object {
        private const val ID = 454
        private const val CHANNEL = "rest"
        const val OPEN = "app.fortyfivelb.REST"
        private val handler = Handler(Looper.getMainLooper())
        var changed: (() -> Unit)? = null
        private fun prefs(c: Context) = c.getSharedPreferences("rest", Context.MODE_PRIVATE)
        private fun manager(c: Context) = c.getSystemService(NotificationManager::class.java)
        private fun remaining(s: JSONObject) =
            s.optLong("paused", s.getLong("end") - System.currentTimeMillis())

        fun current(c: Context): JSONObject? {
            val raw = prefs(c).getString("active", null) ?: return null
            val s = JSONObject(raw)
            if (remaining(s) > 0 && System.currentTimeMillis() < s.getLong("expires")) return s
            clear(c)
            return null
        }

        fun control(c: Context, args: JSONObject) {
            val state = current(c) ?: return
            if (args.optString("workout") != state.getString("workout") ||
                args.optString("source") != state.getString("source")) return
            control(c, state, args.getString("action"))
        }

        private fun control(c: Context, state: JSONObject, action: String) {
            val now = System.currentTimeMillis()
            val left = state.optLong("paused", state.getLong("end") - now)
            if (left <= 0) return clear(c)
            when (action) {
                "skip" -> return clear(c)
                "pause" -> state.put("paused", left)
                "resume" -> {
                    state.put("end", now + left)
                    state.remove("paused")
                }
                "add", "subtract" -> {
                    val delta = if (action == "add") 15000L else -15000L
                    if (left + delta <= 0) return clear(c)
                    val key = if (state.has("paused")) "paused" else "end"
                    state.put(key, state.getLong(key) + delta)
                    state.put("duration", (state.getLong("duration") + delta).coerceAtLeast(1L))
                }
                "expiry" -> return render(c)
                else -> return
            }
            save(c, state)
        }

        fun start(c: Context, data: JSONObject) {
            val duration = data.getLong("seconds") * 1000
            if (duration <= 0) return clear(c)
            val start = data.getLong("start")
            save(c, data.put("duration", duration).put("end", start + duration)
                .put("expires", start + 12 * 3600000L))
        }

        private fun save(c: Context, state: JSONObject) {
            state.put("revision", UUID.randomUUID().toString())
            prefs(c).edit().putString("active", state.toString()).apply()
            render(c)
        }

        fun sync(c: Context, args: JSONObject) {
            val s = current(c) ?: return
            if (args.optString("workout") != s.getString("workout")) return
            if (args.optBoolean("finished")) return clear(c)
            if (args.optString("source") != s.getString("source")) return
            if (args.optBoolean("removed")) return clear(c)
            if (args.has("next") && args.getString("next") != s.getString("next")) {
                save(c, s.put("next", args.getString("next")))
            }
        }

        private fun clear(c: Context) {
            handler.removeCallbacksAndMessages(null)
            prefs(c).edit().remove("active").apply()
            manager(c).cancel(ID)
        }

        private fun action(c: Context, s: JSONObject, name: String): PendingIntent {
            val intent = Intent(c, RestActions::class.java).setAction(name)
                .setData(Uri.parse("fit45://rest/" + s.getString("revision")))
            return PendingIntent.getBroadcast(c, ID, intent, PendingIntent.FLAG_IMMUTABLE)
        }

        // SystemUI owns the second-by-second clock and timeout even if the process
        // dies. The looper only refreshes the progress bar while scheduled.
        fun render(context: Context) {
            val c = context.applicationContext
            handler.removeCallbacksAndMessages(null)
            val s = current(c) ?: return
            val nm = manager(c)
            if (!nm.areNotificationsEnabled()) return
            val paused = s.has("paused")
            val left = remaining(s).coerceAtLeast(1)
            val lifetime = s.getLong("expires") - System.currentTimeMillis()
            val timeout = (if (paused) lifetime else minOf(left, lifetime)).coerceAtLeast(1)
            val total = s.getLong("duration")
            val open = Intent(c, MainActivity::class.java).setAction(OPEN)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                .putExtra("revision", s.getString("revision"))
            val b = if (Build.VERSION.SDK_INT >= 26) {
                if (nm.getNotificationChannel(CHANNEL) == null) {
                    nm.createNotificationChannel(NotificationChannel(CHANNEL, "组间休息",
                        NotificationManager.IMPORTANCE_LOW).apply {
                        setSound(null, null)
                        enableVibration(false)
                        setShowBadge(false)
                    })
                }
                if (nm.getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) return
                Notification.Builder(c, CHANNEL).setTimeoutAfter(timeout)
            } else {
                c.getSystemService(AlarmManager::class.java).setAndAllowWhileIdle(
                    AlarmManager.RTC, System.currentTimeMillis() + timeout, action(c, s, "expiry"))
                Notification.Builder(c).setPriority(Notification.PRIORITY_LOW)
            }
            val seconds = (left + 999) / 1000
            val time = "${seconds / 60}:${(seconds % 60).toString().padStart(2, '0')}"
            b.setSmallIcon(R.drawable.ic_rest).setOngoing(true).setOnlyAlertOnce(true)
                .setCategory(Notification.CATEGORY_STOPWATCH)
                .setContentIntent(PendingIntent.getActivity(c, ID, open,
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
                .setContentTitle(if (paused) "休息已暂停 · $time" else "组间休息")
                .setContentText(s.getString("next"))
                .setProgress(1000, (1000 - left * 1000 / total).coerceIn(0, 1000).toInt(), false)
                .setShowWhen(!paused).setUsesChronometer(!paused)
                .setChronometerCountDown(true).setWhen(s.getLong("end"))
                .addAction(0, if (paused) "继续" else "暂停", action(c, s, if (paused) "resume" else "pause"))
                .addAction(0, "+15s", action(c, s, "add"))
                .addAction(0, "跳过", action(c, s, "skip"))
            try {
                nm.notify(ID, b.build())
            } catch (_: SecurityException) {
                return // Permission may have changed since the check.
            }
            if (!paused) handler.postDelayed({ render(c) }, minOf(3000L, timeout))
        }
    }
}
