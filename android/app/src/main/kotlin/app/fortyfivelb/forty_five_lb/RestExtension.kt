package app.fortyfivelb.forty_five_lb

import java.util.Calendar

/** A manual extension is a new interval, never a new set or a new session. */
internal object RestExtension {
    const val SECONDS = 30L
    const val DURATION = SECONDS * 1000
    const val SESSION = 12 * 3600_000L

    fun eligible(now: Long, end: Long, expires: Long): Boolean {
        if (now < end || now - end >= RestReminder.LIFETIME || expires - now < DURATION) return false
        // Match Workout.resumableAt using the source set, not the workout ID
        // or the previous extension. A live timer may itself cross midnight.
        val source = expires - SESSION
        if (source > now) return false
        val midnight = Calendar.getInstance().apply {
            timeInMillis = now
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        return source >= midnight.timeInMillis
    }
}
