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
        if (intent.action == "expiry") return expire(context, revision)
        val state = stored(context) ?: return
        if (revision != state.getString("revision")) return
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
            if (now - end < RestReminder.LIFETIME && RestReminder.enabled(c)) {
                edit.putString("completed", s.put("completed", true).toString()).commit()
                RestReminder.show(c, s, now, true)
                if (Build.VERSION.SDK_INT < 26) {
                    c.getSystemService(AlarmManager::class.java).setAndAllowWhileIdle(
                        AlarmManager.RTC, end + RestReminder.LIFETIME,
                        RestReminder.action(c, s, "dismiss"))
                }
            } else edit.apply()
            return null
        }

        fun control(c: Context, args: JSONObject) {
            val state = stored(c) ?: return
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
                    state.put("duration", (state.getLong("duration") + delta).coerceAtLeast(1L))
                }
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
            stored(c)?.let { RestReminder.cancel(c, it) }
            manager(c).cancel(RestReminder.DONE)
            state.put("revision", UUID.randomUUID().toString())
            prefs(c).edit().remove("completed").putString("active", state.toString()).apply()
            render(c)
        }

        fun sync(c: Context, args: JSONObject) {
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
            RestReminder.cancel(c, s)
            manager(c).cancel(RestReminder.LIVE)
        }

        private fun clear(c: Context) {
            stored(c)?.let { stop(c, it) }
            prefs(c).edit().remove("active").remove("completed").apply()
            manager(c).cancel(RestReminder.DONE)
        }

        fun render(context: Context) {
            val c = context.applicationContext
            unschedule(c)
            val s = current(c) ?: return
            RestReminder.cancel(c, s)
            if (!RestReminder.enabled(c)) {
                manager(c).cancel(RestReminder.LIVE)
                return
            }
            RestReminder.schedule(c, s, handler)
            tick(c, s)
        }

        private fun tick(c: Context, s: JSONObject) {
            val now = System.currentTimeMillis()
            val left = minOf(s.getLong("end"), s.getLong("expires")) - now
            if (!s.has("paused") && left <= 0) return expire(c, s.getString("revision"))
            RestReminder.show(c, s, now, false)
            if (s.has("paused")) return
            if (!c.getSystemService(android.os.PowerManager::class.java).isInteractive) {
                // SystemUI keeps counting. Resume the bar on the first visible frame.
                wake = object : BroadcastReceiver() {
                    override fun onReceive(context: Context, intent: Intent) = render(context)
                }
                c.registerReceiver(wake, IntentFilter(Intent.ACTION_SCREEN_ON))
                handler.postDelayed({ render(c) }, left)
                return
            }
            val delay = RestFrame(s.getLong("duration"), left).delay
            handler.postDelayed({ tick(c, s) },
                (now + delay - System.currentTimeMillis()).coerceAtLeast(1))
        }
    }
}
