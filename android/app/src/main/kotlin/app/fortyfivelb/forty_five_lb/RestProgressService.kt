package app.fortyfivelb.forty_five_lb

import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper

/** Keep the existing single ticker runnable while SystemUI owns the screen.
 * No wake lock, restart or extension of the short-service window. */
class RestProgressService : Service() {
    private val handler = Handler(Looper.getMainLooper())

    override fun onBind(intent: Intent?) = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // A pause, skip or replacement can win the race with service creation.
        val state = RestActions.current(this)
        if (state == null || state.has("paused") || !RestReminder.enabled(this)) {
            stopSelf(startId)
        } else if (running == null) {
            try {
                startForeground(RestReminder.LIVE,
                    RestReminder.notification(this, state, System.currentTimeMillis(), false))
                running = this
                handler.postDelayed({ finish() }, 165_000L)
            } catch (_: IllegalStateException) {
                stopSelf(startId)
            } catch (_: SecurityException) {
                stopSelf(startId)
            }
        }
        return START_NOT_STICKY
    }

    override fun onTimeout(startId: Int) = finish()

    private fun finish() {
        // Keep the same notification for pause and the ordinary timer fallback.
        if (running === this) {
            running = null
            stopForeground(STOP_FOREGROUND_DETACH)
        }
        stopSelf()
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        if (running === this) running = null
        super.onDestroy()
    }

    companion object {
        private var running: RestProgressService? = null

        fun stop() = running?.finish()

        fun ensure(c: Context) {
            if (running != null) return
            // Start only when permitted. A normal service start lets a stale
            // request exit without having to post a foreground notification.
            try {
                c.startService(Intent(c, RestProgressService::class.java))
            } catch (_: IllegalStateException) {
                // Background launch denied. The existing alarm remains armed.
            } catch (_: SecurityException) {
                // System policy disallows the service.
            }
        }
    }
}
