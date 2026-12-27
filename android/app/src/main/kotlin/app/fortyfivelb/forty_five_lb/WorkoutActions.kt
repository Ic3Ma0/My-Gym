package app.fortyfivelb.forty_five_lb

import android.app.*
import android.content.*
import android.os.Build
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import java.util.UUID
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone

class WorkoutActions : BroadcastReceiver() {
    companion object {
        private const val channel = "training"
        private const val lockId = 451
        private const val reminderId = 452
        private fun prefs(c: Context) = c.getSharedPreferences("workout", Context.MODE_PRIVATE)
        private fun manager(c: Context) = c.getSystemService(NotificationManager::class.java)
        private fun builder(c: Context): Notification.Builder {
            val b = if (Build.VERSION.SDK_INT >= 26) {
                manager(c).createNotificationChannel(NotificationChannel(channel,"训练", NotificationManager.IMPORTANCE_DEFAULT))
                Notification.Builder(c, channel)
            } else Notification.Builder(c)
            return b.setSmallIcon(android.R.drawable.ic_menu_agenda).setVisibility(Notification.VISIBILITY_PUBLIC)
                .setContentIntent(PendingIntent.getActivity(c,0,Intent(c,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
        }
        fun clear(c: Context, refresh: Boolean = true) {
            if (!prefs(c).contains("lock")) return
            prefs(c).edit().remove("lock").commit()
            manager(c).cancel(lockId)
            if (refresh) RestActions.refreshControl(c)
        }

        internal fun finish(c: Context, workout: String) {
            if (snapshot(c)?.optString("workout") == workout) clear(c, false)
        }

        internal fun hideFallback(c: Context) = manager(c).cancel(lockId)
        // Runs on the main thread, serialized with onReceive and showLock.
        fun retireRecordedLock(c: Context, ids: List<String>): Boolean {
            val state = prefs(c)
            val payload = state.getString("lock", null) ?: return true
            if (JSONObject(payload).optString("token") !in ids) return true
            if (!state.edit().remove("lock").commit()) return false
            manager(c).cancel(lockId)
            return true
        }
        private fun available(c: Context, row: JSONObject): Boolean {
            val now = System.currentTimeMillis()
            val anchor = row.optLong("anchor", 0)
            val limit = row.optInt("limit")
            val nm = manager(c)
            // The snapshot is shared. Check only the sending channel in canWrite.
            return nm.areNotificationsEnabled() &&
                now >= anchor && now < row.optLong("expires") && anchor > 0 &&
                row.optString("workout").isNotBlank() && row.optString("exercise").isNotBlank() &&
                row.optDouble("kg").isFinite() && row.optDouble("kg") >= 0 &&
                row.optInt("reps") > 0 && row.optInt("completed", -1) in 0 until limit &&
                row.optInt("targetSets") in 1..12 && row.optInt("restSeconds") >= 0
        }

        private fun snapshot(c: Context) = prefs(c).getString("lock", null)
            ?.let { JSONObject(it) }?.takeIf { available(c, it) }

        internal fun control(c: Context, rest: JSONObject): PendingIntent? {
            val row = snapshot(c) ?: return null
            if (row.optString("workout") != rest.optString("workout")) return null
            return SetControl.intent(c, row, rest)
        }

        fun showLock(c: Context, row: JSONObject, refresh: Boolean = true) {
            val anchor = row.optLong("anchor", 0)
            val midnight = Calendar.getInstance().apply {
                timeInMillis = anchor
                add(Calendar.DATE, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            row.put("token", UUID.randomUUID().toString())
            row.put("expires", minOf(anchor + RestExtension.SESSION, midnight.timeInMillis))
            if (!available(c, row)) {
                clear(c, refresh)
                return
            }
            if (!prefs(c).edit().putString("lock", row.toString()).commit()) return clear(c)
            if (refresh) RestActions.refreshControl(c)
        }

        internal fun fallback(c: Context) {
            val row = snapshot(c) ?: return
            val view = SetControl.view(c, SetControl.intent(c, row), "")
            val note = builder(c).setVisibility(Notification.VISIBILITY_PRIVATE)
                .setContentTitle(c.getString(R.string.next_set))
                .setStyle(Notification.DecoratedCustomViewStyle())
                .setCustomContentView(view).setCustomBigContentView(view)
                .setOnlyAlertOnce(true).setOngoing(true).setShowWhen(false)
            if (Build.VERSION.SDK_INT >= 26) {
                note.setTimeoutAfter((row.getLong("expires") - System.currentTimeMillis()).coerceAtLeast(1))
                note.setGroup("workout_controls").setGroupAlertBehavior(Notification.GROUP_ALERT_SUMMARY)
            }
            manager(c).notify(lockId, note.build())
        }
        fun reminders(c: Context, days: Set<String>) {
            prefs(c).edit().putStringSet("days",days).commit()
            val alarm = c.getSystemService(AlarmManager::class.java)
            for (day in 1..7) {
                val intent = Intent(c,WorkoutActions::class.java).setAction("day").putExtra("day",day)
                val pending = PendingIntent.getBroadcast(c,500+day,intent,PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
                alarm.cancel(pending)
                if (!days.contains(day.toString())) continue
                val time = Calendar.getInstance()
                time.set(Calendar.HOUR_OF_DAY,8); time.set(Calendar.MINUTE,0); time.set(Calendar.SECOND,0); time.set(Calendar.MILLISECOND,0)
                while(time.get(Calendar.DAY_OF_WEEK)!=day%7+1 || time.timeInMillis<=System.currentTimeMillis()) time.add(Calendar.DATE,1)
                alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,time.timeInMillis,pending)
            }
        }
    }
    override fun onReceive(c: Context, intent: Intent) {
        when(intent.action) {
            "log" -> {
                val payload = prefs(c).getString("lock",null) ?: return
                val row=JSONObject(payload)
                val id=row.getString("token")
                if(id!=intent.data?.lastPathSegment) return
                if (!available(c, row)) return clear(c)
                val path = intent.data?.pathSegments ?: return
                if (path.size > 1 && !RestActions.accepts(c, path.first(), path[1])) return
                if (!SetControl.canWrite(c, path.getOrNull(1))) return
                val now = System.currentTimeMillis()
                if (now - row.optLong("lastTap") < 600) return
                val folder = File(c.filesDir, "lock-sets")
                val output = File(folder, "$id.json")
                if (output.exists()) return clear(c)
                try {
                    folder.mkdirs()
                    val clock = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US).apply {
                        timeZone = TimeZone.getTimeZone("UTC")
                    }
                    val event = JSONObject(row, arrayOf("workout", "exercise", "exerciseId", "kg", "reps", "targetSets"))
                        .put("eventId", id).put("time", clock.format(java.util.Date(now)))
                    val temp = File(folder, "$id.tmp")
                    temp.writeText(event.toString())
                    android.system.Os.rename(temp.path, output.path)
                } catch (e: Exception) {
                    manager(c).notify(453, builder(c).setContentTitle("这组未能保存，请打开 My Gym 重试").build())
                    return
                }
                // Rotate before publishing either notification. A queued tap
                // cannot use the old capability even if SystemUI is still binding.
                val done = row.getInt("completed") + 1
                row.put("completed", done).put("anchor", now).put("lastTap", now)
                showLock(c, row, false)
                val name = row.getString("exercise")
                val next = if (done < row.getInt("limit")) {
                    "接下来 · $name · 第${done + 1}组"
                } else row.optString("afterGoal", "$name · 已达目标")
                RestActions.start(c, JSONObject().put("seconds", row.getInt("restSeconds"))
                    .put("source", id).put("start", now)
                    .put("workout", row.getString("workout")).put("exercise", name)
                    .put("next", next))
                RestActions.changed?.invoke()
            }
            "day" -> {
                manager(c).notify(reminderId,builder(c).setAutoCancel(true).setContentTitle("My Gym · 今天是训练日").setContentText("打开今日训练，看看今天可练的动作。").build())
                reminders(c,prefs(c).getStringSet("days",emptySet())!!.toSet())
            }
            Intent.ACTION_BOOT_COMPLETED,Intent.ACTION_TIMEZONE_CHANGED,Intent.ACTION_TIME_CHANGED -> {
                reminders(c,prefs(c).getStringSet("days",emptySet())!!.toSet())
                RestActions.render(c)
            }
        }
    }
}
