package app.fortyfivelb.forty_five_lb

import android.content.Context

internal object RestMotion {
    const val ORIGINAL = 9
    const val FRAMES = 24
    private const val KEY = "motion"
    private fun prefs(c: Context) = c.getSharedPreferences("rest", Context.MODE_PRIVATE)
    fun valid(id: Int) = id in 0..ORIGINAL
    fun read(c: Context) = prefs(c).getInt(KEY, 0).takeIf(::valid) ?: 0
    fun save(c: Context, id: Int) {
        require(valid(id))
        prefs(c).edit().putInt(KEY, id).apply()
    }

    // Keep the XML flip interval in both layouts in sync. Ten steps per
    // second avoids sampling the same pose on every tick of faster loops.
    const val STEP_MS = 100L
    fun phase(left: Long): Int =
        Math.floorMod(-((left + STEP_MS - 1) / STEP_MS), FRAMES.toLong()).toInt()

    fun animate(paused: Boolean, interactive: Boolean, saver: Boolean, scale: Float) =
        !paused && interactive && !saver && scale > 0f

    // One 2.4-second SystemUI loop. The runner takes three strides.
    fun pose(id: Int, index: Int): Int {
        val cycles = when (id) {
            5 -> 3
            6, 7 -> 2
            8 -> 3
            else -> 1
        }
        return index * cycles % FRAMES
    }
}
