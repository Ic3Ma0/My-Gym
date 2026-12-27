package app.fortyfivelb.forty_five_lb

import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock

/** Keep the existing single ticker runnable while SystemUI owns the screen.
 * Never restart or extend the short-service window. */
class RestProgressService : Service() {
    private val handler = Handler(Looper.getMainLooper())

    private var cutoff = 0L
    private var cpu: PowerManager.WakeLock? = null

    // Handler delays use uptime and stop during suspend. Only bridge a
    // rest without exact access, bounded by the original service window.
    private fun updateCpu(end: Long) {
        cpu?.let { if (it.isHeld) it.release() }
        cpu = null
        val timeout = minOf(cutoff - SystemClock.elapsedRealtime(),
            end - System.currentTimeMillis() + 1_000)
        if (end == 0L || timeout <= 0 || RestReminder.hasExactAlarm) return
        val power = getSystemService(PowerManager::class.java)
        try {
            cpu = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "MyGym:rest").apply {
                setReferenceCounted(false)
                acquire(timeout)
            }
        } catch (_: SecurityException) { /* Leave the fallback alarm armed. */ }
    }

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
                cutoff = SystemClock.elapsedRealtime() + 165_000L
                updateCpu(minOf(state.getLong("end"), state.getLong("expires")))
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
            updateCpu(0)
            running = null
            stopForeground(STOP_FOREGROUND_DETACH)
        }
        stopSelf()
    }

    override fun onDestroy() {
        updateCpu(0)
        handler.removeCallbacksAndMessages(null)
        if (running === this) running = null
        super.onDestroy()
    }

    companion object {
        private var running: RestProgressService? = null

        fun stop() = running?.finish()

        fun ensure(c: Context, end: Long) {
            running?.let { return it.updateCpu(end) }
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
