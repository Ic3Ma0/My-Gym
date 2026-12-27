package app.fortyfivelb.forty_five_lb

import android.app.*
import android.content.*
import android.os.Build
import android.os.Handler
import android.os.Looper
import org.json.JSONObject
import java.util.UUID

/** All transitions run on the main looper, including cold notification actions. */
class RestActions : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val revision = intent.data?.lastPathSegment ?: return
        if (intent.action == "dismiss") {
            if (stored(context, "completed")?.getString("revision") == revision) clear(context)
            return
        }
        if (intent.action == "extend") {
            val now = System.currentTimeMillis()
            val done = stored(context, "completed") ?: return
            if (done.getString("revision") != revision || stored(context) != null) return
            if (!RestExtension.eligible(now, done.getLong("end"), done.getLong("expires"))) {
                return clear(context)
            }
            // save consumes completed and rotates both tokens on the main
            // looper before rendering. A second tap cannot restart this timer.
            done.remove("completed")
            begin(context, done.put("seconds", RestExtension.SECONDS).put("start", now))
            changed?.invoke()
            return
        }
        if (intent.action == "expiry") return expire(context, revision)
        val state = stored(context) ?: run {
            // The expiry callback may have just replaced the visible skip button.
            if (intent.action == "skip" && stored(context, "completed")?.getString("revision") == revision) {
                clear(context)
            }
            return
        }
        // Relative button taps within one rest can arrive before SystemUI has
        // rebound the views. Never apply them to another set or an old alarm.
        val relative = intent.action == "add" || intent.action == "subtract"
        val expected = if (relative) state.optString("interval", state.getString("revision"))
            else state.getString("revision")
        if (revision != expected) return
        control(context, state, intent.action ?: return)
        changed?.invoke()
    }

    companion object {
        const val OPEN = "app.fortyfivelb.REST"
        private val handler = Handler(Looper.getMainLooper())
        var changed: (() -> Unit)? = null
        private fun prefs(c: Context) = c.getSharedPreferences("rest", Context.MODE_PRIVATE)
        private fun manager(c: Context) = c.getSystemService(NotificationManager::class.java)
        private fun stored(c: Context, key: String = "active") =
            prefs(c).getString(key, null)?.let { JSONObject(it) }

        internal fun accepts(c: Context, revision: String, key: String): Boolean {
            val now = System.currentTimeMillis()
            val s = stored(c, key) ?: return false
            if (revision != s.getString("revision") || now >= s.getLong("expires")) return false
            return s.has("paused") || now < s.getLong("end") + if (key == "completed") RestReminder.LIFETIME else 0L
        }

        private val fallbackHandler = Handler(Looper.getMainLooper())

        internal fun refreshControl(context: Context) {
            val c = context.applicationContext
            val s = stored(c)
            if (s != null) return render(c)
            val done = stored(c, "completed")
            if (done != null && accepts(c, done.getString("revision"), "completed") &&
                manager(c).activeNotifications.any { it.id == RestReminder.DONE }) {
                RestReminder.show(c, done, System.currentTimeMillis(), true, update = true)
                afterAlert(c, done)
            } else WorkoutActions.fallback(c)
        }

        private fun afterAlert(c: Context, s: JSONObject) {
            fallbackHandler.removeCallbacksAndMessages(null)
            if (WorkoutActions.control(c, s) == null || (Build.VERSION.SDK_INT >= 26 &&
                manager(c).getNotificationChannel("rest_finished")?.importance == NotificationManager.IMPORTANCE_NONE)) {
                return WorkoutActions.fallback(c)
            }
            WorkoutActions.hideFallback(c)
            val until = minOf(s.getLong("end") + RestReminder.LIFETIME, s.getLong("expires"))
            // SystemUI removes the alert after 90 s even if our process has
            // died. Reuse the revision-bound dismissal as a non-waking backup.
            if (Build.VERSION.SDK_INT >= 26) {
                c.getSystemService(AlarmManager::class.java).set(
                    AlarmManager.RTC, until, RestReminder.action(c, s, "dismiss"))
            }
            fallbackHandler.postDelayed({
                if (stored(c, "completed")?.getString("revision") == s.getString("revision")) {
                    clear(c)
                }
            }, (until - System.currentTimeMillis()).coerceAtLeast(1))
        }

        fun open(c: Context, revision: String?): JSONObject? {
            val s = current(c) ?: stored(c, "completed") ?: return null
            if (revision != s.getString("revision")) return null
            if (s.has("completed")) {
                clear(c)
                if (System.currentTimeMillis() - s.getLong("end") >= RestReminder.LIFETIME) return null
            }
            return s
        }

        fun expire(c: Context, revision: String) {
            if (stored(c)?.getString("revision") != revision) return
            render(c)
            changed?.invoke()
        }

        fun current(c: Context): JSONObject? {
            val s = stored(c) ?: return null
            val now = System.currentTimeMillis()
            val end = s.getLong("end")
            if (now >= s.getLong("expires")) {
                clear(c)
                return null
            }
            if (s.has("paused") || now < end) return s
            // Consume before notifying. Reads, alarms and UI callbacks are all
            // serialized on the main looper and only the winner sees active.
            stop(c, s)
            val edit = prefs(c).edit().remove("active")
            if (RestReminder.timely(now, end) && RestReminder.enabled(c)) {
                edit.putString("completed", s.put("completed", true).toString()).commit()
                RestReminder.show(c, s, now, true)
                afterAlert(c, s)
                if (Build.VERSION.SDK_INT < 26) {
                    c.getSystemService(AlarmManager::class.java).setAndAllowWhileIdle(
                        AlarmManager.RTC, minOf(s.getLong("expires"), end + RestReminder.LIFETIME),
                        RestReminder.action(c, s, "dismiss"))
                }
            } else {
                edit.apply()
                WorkoutActions.fallback(c)
            }
            return null
        }

        fun control(c: Context, args: JSONObject) {
            val state = stored(c) ?: stored(c, "completed")?.takeIf { args.optString("action") == "skip" }
                ?: return
            if (args.optString("workout") != state.getString("workout") ||
                args.optString("source") != state.getString("source")) return
            control(c, state, args.getString("action"))
        }

        private fun control(c: Context, state: JSONObject, action: String) {
            val now = System.currentTimeMillis()
            val left = state.optLong("paused", state.getLong("end") - now)
            if (left <= 0 || now >= state.getLong("expires")) return clear(c)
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
                }
                else -> return
            }
            save(c, state)
        }

        fun start(c: Context, data: JSONObject) {
            begin(c, data.put("expires", data.getLong("start") + RestExtension.SESSION))
        }

        private fun begin(c: Context, data: JSONObject) {
            val duration = data.getLong("seconds") * 1000
            if (duration <= 0) return clear(c)
            val start = data.getLong("start")
            save(c, data.put("interval", UUID.randomUUID().toString())
                .put("duration", duration).put("end", start + duration))
        }

        private fun save(c: Context, state: JSONObject) {
            stored(c)?.let { RestReminder.cancel(c, it) }
            manager(c).cancel(RestReminder.DONE)
            state.put("revision", UUID.randomUUID().toString())
            prefs(c).edit().remove("completed").putString("active", state.toString()).apply()
            render(c)
        }

        fun sync(c: Context, args: JSONObject) {
            if (args.optBoolean("finished") || args.optBoolean("removed")) {
                WorkoutActions.finish(c, args.optString("workout"))
            }
            val s = stored(c) ?: stored(c, "completed") ?: return
            if (args.optString("workout") != s.getString("workout")) return
            if (args.optBoolean("finished")) return clear(c)
            if (args.optString("source") != s.getString("source")) return
            if (args.optBoolean("removed")) return clear(c)
            if (!s.has("completed") && args.has("next") && args.getString("next") != s.getString("next")) {
                save(c, s.put("next", args.getString("next")))
            }
        }

        private var wake: BroadcastReceiver? = null

        private fun unschedule(c: Context) {
            handler.removeCallbacksAndMessages(null)
            wake?.let { c.applicationContext.unregisterReceiver(it) }
            wake = null
        }

        private fun stop(c: Context, s: JSONObject) {
            unschedule(c)
            RestProgressService.stop()
            RestReminder.cancel(c, s)
            manager(c).cancel(RestReminder.LIVE)
        }

        private fun clear(c: Context) {
            stored(c)?.let { stop(c, it) }
            prefs(c).edit().remove("active").remove("completed").apply()
            manager(c).cancel(RestReminder.DONE)
            WorkoutActions.fallback(c)
        }

        fun render(context: Context) {
            val c = context.applicationContext
            unschedule(c)
            val s = current(c) ?: return
            RestReminder.cancel(c, s)
            if (!RestReminder.enabled(c)) {
                RestProgressService.stop()
                manager(c).cancel(RestReminder.LIVE)
                WorkoutActions.fallback(c)
                return
            }
            if (WorkoutActions.control(c, s) != null) WorkoutActions.hideFallback(c)
            else WorkoutActions.fallback(c)
            RestReminder.schedule(c, s, handler)
            if (s.has("paused")) RestProgressService.stop()
            else RestProgressService.ensure(c, minOf(s.getLong("end"), s.getLong("expires")))
            tick(c, s)
        }

        private fun tick(c: Context, s: JSONObject) {
            val now = System.currentTimeMillis()
            val left = s.getLong("end") - now
            val lifetime = s.getLong("expires") - now
            if (lifetime <= 0 || (!s.has("paused") && left <= 0)) {
                return expire(c, s.getString("revision"))
            }
            RestReminder.show(c, s, now, false)
            if (s.has("paused")) return
            if (!c.getSystemService(android.os.PowerManager::class.java).isInteractive) {
                // Skip bitmap updates until the screen becomes interactive again.
                wake = object : BroadcastReceiver() {
                    override fun onReceive(context: Context, intent: Intent) {
                        if (wake === this) render(context)
                    }
                }
                c.registerReceiver(wake, IntentFilter(Intent.ACTION_SCREEN_ON))
                handler.postDelayed({ expire(c, s.getString("revision")) },
                    (minOf(left, lifetime) + now - System.currentTimeMillis()).coerceAtLeast(1))
                return
            }
            val delay = RestFrame(s.getLong("duration"), left).delay
            handler.postDelayed({
                if (stored(c)?.getString("revision") == s.getString("revision")) tick(c, s)
            },
                (now + delay - System.currentTimeMillis()).coerceAtLeast(1))
        }
    }
}
