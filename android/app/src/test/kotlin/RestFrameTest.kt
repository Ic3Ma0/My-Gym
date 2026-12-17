package app.fortyfivelb.forty_five_lb

// JVM smoke test. Run main with the debug classes and android.jar on the classpath.
fun main() {
    for (ms in 1L..60_000L) {
        val frame = RestFrame(60_000, ms)
        check(frame.seconds == (ms + 999) / 1000)
        check(frame.progress + frame.seconds == 60L)
        check(frame.delay in 1..1000)
        check(RestFrame(60_000, ms - frame.delay).progress == frame.progress + 1)
        check(RestFrame(75_000, ms + 15_000).progress == frame.progress)
        if (ms > 15_000) check(RestFrame(45_000, ms - 15_000).progress == frame.progress)
    }
    check(RestFrame(60_000, -500).progress == 60)
    check(RestFrame(60_000, 61_000).progress == 0)
    check(RestReminder.label("接下来 · 平板杠铃卧推 · 第3组") == "平板杠铃卧推 · 第 3 组")
    check(RestReminder.label("卷腹 · 已达目标") == "卷腹 · 已达目标")
    val longName = "Incline Barbell Bench Press with Pause"
    check(RestReminder.label("接下来 · $longName · 第12组") == "第 12 组 · $longName")
    check(RestReminder.label("接下来 · 上斜杠铃卧推 · 第2组") == "上斜杠铃卧推 · 第 2 组")
}
