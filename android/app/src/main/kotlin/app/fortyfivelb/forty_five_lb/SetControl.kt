package app.fortyfivelb.forty_five_lb

import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.widget.RemoteViews
import org.json.JSONObject

/** SystemUI receives a capability, never the exercise or load. */
internal object SetControl {
    // Recheck at delivery: a PendingIntent may predate a lock or privacy change.
    fun canWrite(c: Context, phase: String?): Boolean {
        return try {
            val visibility = if (Build.VERSION.SDK_INT >= 26) {
                val channel = when (phase) {
                    null -> "training"
                    "active" -> "rest"
                    "completed" -> "rest_finished"
                    else -> return false
                }
                val current = c.getSystemService(NotificationManager::class.java)
                    .getNotificationChannel(channel) ?: return false
                if (current.importance == NotificationManager.IMPORTANCE_NONE) return false
                current.lockscreenVisibility
            } else null
            if (!c.getSystemService(KeyguardManager::class.java).isDeviceLocked) return true
            val resolver = c.contentResolver
            if (Settings.Secure.getInt(resolver, "lock_screen_show_notifications", 0) != 1 ||
                Settings.Secure.getInt(resolver, "lock_screen_allow_private_notifications", 0) != 1) return false
            visibility != Notification.VISIBILITY_SECRET &&
                visibility != Notification.VISIBILITY_PRIVATE
        } catch (_: SecurityException) {
            false
        }
    }

    fun intent(c: Context, row: JSONObject, rest: JSONObject? = null): PendingIntent {
        val uri = Uri.parse("fit45://set").buildUpon()
        if (rest != null) uri.appendPath(rest.getString("revision"))
            .appendPath(if (rest.has("completed")) "completed" else "active")
        uri.appendPath(row.getString("token"))
        val intent = Intent(c, WorkoutActions::class.java).setAction("log").setData(uri.build())
        return PendingIntent.getBroadcast(c, 451, intent, PendingIntent.FLAG_IMMUTABLE)
    }

    fun view(c: Context, action: PendingIntent, title: String) =
        RemoteViews(c.packageName, R.layout.workout_set).apply {
            setTextViewText(R.id.set_title, title)
            setOnClickPendingIntent(R.id.set_log, action)
        }
}
