package app.fortyfivelb.forty_five_lb

import java.util.Calendar

fun main() {
    val start = Calendar.getInstance().apply {
        clear()
        set(2026, Calendar.JANUARY, 10, 9, 0)
    }.timeInMillis
    val expires = start + RestExtension.SESSION
    val end = start + 90_000L
    check(!RestExtension.eligible(end - 1, end, expires))
    check(RestExtension.eligible(end, end, expires))
    check(RestExtension.eligible(end + 89_999L, end, expires))
    check(!RestExtension.eligible(end + 90_000L, end, expires))
    check(!RestExtension.eligible(expires - 29_999, expires - 30_000, expires))
    check(!RestExtension.eligible(expires, expires, expires))
    val midnight = start + 15 * 3600_000L
    check(!RestExtension.eligible(midnight, midnight - 1, midnight - 60_000 + RestExtension.SESSION))

    // A late tap still buys a full interval. Neither a second extension
    // nor a pause/adjustment changes the 30-second denominator.
    val tap = end + 53_246L
    val nextEnd = tap + RestExtension.DURATION
    check(RestExtension.SECONDS == 30L && nextEnd == tap + 30_000L)
    check(RestExtension.eligible(nextEnd + 1, nextEnd, expires))
    for ((elapsed, progress) in listOf(0L to 0, 15_000L to 15, 30_000L to 30, -15_000L to 0)) {
        val frame = RestFrame(RestExtension.DURATION, nextEnd - tap - elapsed)
        check(frame.total == 30 && frame.progress == progress)
    }
}
