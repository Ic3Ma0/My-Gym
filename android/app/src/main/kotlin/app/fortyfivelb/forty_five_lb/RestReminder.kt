package app.fortyfivelb.forty_five_lb

import android.app.*
import android.content.*
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.provider.Settings
import org.json.JSONObject

internal class RestFrame(duration: Long, val left: Long) {
    val seconds = (left.coerceAtLeast(0) + 999) / 1000
    val total = ((duration + 999) / 1000).coerceAtLeast(1).toInt()
    val progress = (total - seconds).coerceAtLeast(0).toInt()
    val delay = (left.coerceAtLeast(1) - 1) % 1000 + 1
}

internal object RestReminder {
    const val LIVE = 454
    const val DONE = 455
    const val LIFETIME = 90_000L
    // Allow ordinary scheduling jitter, never replay an old alert on thaw.
    fun timely(now: Long, end: Long) = now - end in 0..2_000L

    private const val CHANNEL = "rest"
    private const val FINISHED = "rest_finished"
    var hasExactAlarm = false
        private set
    private var listener: AlarmManager.OnAlarmListener? = null

    fun action(c: Context, s: JSONObject, name: String): PendingIntent {
        val token = if (name == "add" || name == "subtract")
            s.optString("interval", s.getString("revision")) else s.getString("revision")
        val intent = Intent(c, RestActions::class.java).setAction(name)
            .setData(Uri.parse("fit45://rest/" + token))
        return PendingIntent.getBroadcast(c, LIVE, intent, PendingIntent.FLAG_IMMUTABLE)
    }

    fun cancel(c: Context, s: JSONObject) {
        val alarms = c.getSystemService(AlarmManager::class.java)
        listener?.let { alarms.cancel(it) }
        listener = null
        hasExactAlarm = false
        alarms.cancel(action(c, s, "expiry"))
    }

    fun schedule(c: Context, s: JSONObject, handler: Handler) {
        val alarms = c.getSystemService(AlarmManager::class.java)
        val at = if (s.has("paused")) s.getLong("expires")
            else minOf(s.getLong("end"), s.getLong("expires"))
        val intent = action(c, s, "expiry")
        if (s.has("paused")) {
            alarms.set(AlarmManager.RTC, at, intent)
            return
        }
        // One durable alarm per revision. No special alarm access request.
        if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()) {
            try {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
                hasExactAlarm = true
                return
            } catch (_: SecurityException) { /* Access revoked during scheduling. */ }
        }
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
        // A listener is precise while the process remains eligible. Android may
        // discard it on caching, so it cannot replace the PendingIntent above.
        val callback = AlarmManager.OnAlarmListener {
            RestActions.expire(c, s.getString("revision"))
        }
        listener = callback
        try {
            alarms.setExact(AlarmManager.RTC_WAKEUP, at, "rest", callback, handler)
        } catch (_: SecurityException) { listener = null }
    }

    fun enabled(c: Context): Boolean {
        val nm = c.getSystemService(NotificationManager::class.java)
        if (!nm.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT < 26) return true
        if (nm.getNotificationChannel(CHANNEL) == null) {
            nm.createNotificationChannel(NotificationChannel(CHANNEL, "组间休息",
                NotificationManager.IMPORTANCE_LOW).apply {
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
            })
        }
        // Preserve the old channel as the user's master opt-out.
        return nm.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE
    }

    private val setSuffix = Regex("第([0-9]+)组$")

    fun label(next: String): String {
        val text = next.removePrefix("接下来 · ").replace(setSuffix, "第 $1 组")
        val split = text.lastIndexOf(" · ")
        if (split < 0) return text
        val exercise = text.substring(0, split)
        // SystemUI truncates the second line at large font scales. Put the
        // set first for long names without cutting through a character.
        val width = exercise.sumOf { if (it.code < 128) 1L else 2L }
        return if (width > 16) text.substring(split + 3) + " · " + exercise else text
    }

    fun show(c: Context, s: JSONObject, now: Long, complete: Boolean, update: Boolean = false) {
        if (complete && Build.VERSION.SDK_INT >= 26 &&
            c.getSystemService(NotificationManager::class.java)
                .getNotificationChannel(FINISHED)?.importance == NotificationManager.IMPORTANCE_NONE) return
        val n = notification(c, s, now, complete, update)
        try {
            c.getSystemService(NotificationManager::class.java).notify(if (complete) DONE else LIVE, n)
        } catch (_: SecurityException) { /* Permission changed after enabled(). */ }
    }

    fun notification(c: Context, s: JSONObject, now: Long, complete: Boolean, update: Boolean = false): Notification {
        val nm = c.getSystemService(NotificationManager::class.java)
        val id = if (complete) DONE else LIVE
        val paused = s.has("paused")
        val end = s.getLong("end")
        val left = s.optLong("paused", end - now).coerceAtLeast(1)
        val expires = s.getLong("expires")
        val timeout = when {
            complete -> minOf(end + LIFETIME, expires)
            paused -> expires
            else -> minOf(end, expires)
        } - now
        val b = if (Build.VERSION.SDK_INT >= 26) {
            if (complete && nm.getNotificationChannel(FINISHED) == null) {
                nm.createNotificationChannel(NotificationChannel(FINISHED, "休息结束",
                    NotificationManager.IMPORTANCE_HIGH).apply {
                    setSound(Settings.System.DEFAULT_NOTIFICATION_URI, audioAttributes)
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0, 180, 90, 140)
                    setShowBadge(false)
                })
            }
            Notification.Builder(c, if (complete) FINISHED else CHANNEL)
                .setTimeoutAfter(timeout.coerceAtLeast(1))
        } else {
            Notification.Builder(c).apply {
                if (complete) {
                    setPriority(Notification.PRIORITY_HIGH)
                    setDefaults(Notification.DEFAULT_SOUND or Notification.DEFAULT_VIBRATE)
                } else setPriority(Notification.PRIORITY_LOW)
            }
        }
        val open = Intent(c, MainActivity::class.java).setAction(RestActions.OPEN)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            .putExtra("revision", s.getString("revision"))
        val control = WorkoutActions.control(c, s)
        b.setVisibility(Notification.VISIBILITY_PRIVATE)
            .setSmallIcon(R.drawable.ic_rest).setColor(Color.rgb(189, 149, 79))
            .setCategory(Notification.CATEGORY_STOPWATCH)
            .setContentIntent(PendingIntent.getActivity(c, id, open,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
            .setShowWhen(false)
        if (complete) {
            // Android 16 can silently auto-group the alert with the ongoing
            // workout controls. Keep completion in its own notification group.
            b.setGroup(FINISHED).setContentTitle("休息结束").setAutoCancel(true)
                .setOnlyAlertOnce(update)
                .setDeleteIntent(action(c, s, "dismiss"))
            if (control != null) {
                val view = SetControl.view(c, control, "休息结束")
                b.setStyle(Notification.DecoratedCustomViewStyle())
                    .setCustomContentView(view).setCustomBigContentView(view)
            }
            if (RestExtension.eligible(now, end, expires)) {
                b.addAction(0, "再休息 30 秒", action(c, s, "extend"))
            }
        } else {
            // Older builds also adjusted duration. The original seconds survive.
            val frame = RestFrame(s.optLong("seconds", s.getLong("duration") / 1000) * 1000, left)
            val seconds = frame.seconds
            val time = "%02d:%02d".format(seconds / 60, seconds % 60)
            b.setOngoing(true).setOnlyAlertOnce(true)
                .setContentTitle(if (paused) "休息已暂停　$time" else "组间休息　$time")
                .setWhen(end)
            RestMotionView.bind(c, b, s, frame, paused, time, control)
        }
        return b.build()
    }
}
