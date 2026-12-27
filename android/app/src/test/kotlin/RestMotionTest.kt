package app.fortyfivelb.forty_five_lb

fun main() {
    check(!RestMotion.valid(-1) && !RestMotion.valid(10))
    check(RestMotion.ORIGINAL == 9 && RestMotion.valid(9))
    val originalLayout = java.io.File("android/app/src/main/res/layout/rest_original.xml").readText()
    check("<ProgressBar" in originalLayout)
    for (layout in listOf("rest_original", "rest_compact", "rest_expanded")) {
        val xml = java.io.File("android/app/src/main/res/layout/$layout.xml").readText()
        check("<Chronometer" !in xml && "<TextView android:id=\"@+id/rest_clock\"" in xml)
    }
    check("ViewFlipper" !in originalLayout && "ImageView" !in originalLayout)
    for (name in listOf("minus", "toggle", "plus", "skip")) {
        check("@+id/rest_$name" in originalLayout)
    }
    for (id in 0..8) {
        check(RestMotion.valid(id))
        val frames = (0 until RestMotion.FRAMES).map { RestMotion.pose(id, it) }
        check(frames.all { it in 0 until RestMotion.FRAMES })
        check(frames.distinct().size >= 8)
        check(RestMotion.pose(id, RestMotion.FRAMES) == frames.first())
    }
    // Both notification states must actually expose the full local loop.
    for (layout in listOf("rest_compact", "rest_expanded")) {
        val xml = java.io.File("android/app/src/main/res/layout/$layout.xml").readText()
        val loop = xml.substringAfter("<ViewFlipper ").substringBefore("</ViewFlipper>")
        check(loop.contains("android:autoStart=\"true\""))
        check(loop.contains("android:flipInterval=\"${RestMotion.STEP_MS}\""))
        for (slot in 0 until RestMotion.FRAMES) check(loop.contains("@+id/pose$slot\""))
    }
    for (id in 0 until RestMotion.ORIGINAL) {
        // A host that suppresses auto-flipping sees a different first pose
        // each second. A running host continues from its last local pose.
        for (left in 2000L..105000L step 1000) {
            val first = RestMotion.phase(left)
            val next = RestMotion.phase(left - 1000)
            check(RestMotion.pose(id, first) != RestMotion.pose(id, next))
            check(RestMotion.pose(id, first + 10) == RestMotion.pose(id, next))
            check(first == RestMotion.phase(left - 99))
        }
    }
    check(RestMotion.animate(false, true, false, 1f))
    check(!RestMotion.animate(true, true, false, 1f))
    check(!RestMotion.animate(false, false, false, 1f))
    check(!RestMotion.animate(false, true, true, 1f))
    check(!RestMotion.animate(false, true, false, 0f))
    val original = 90_000L
    val half = RestFrame(original, 44_321)
    val shorter = RestFrame(original, 44_321 - 15_000)
    val back = RestFrame(original, 44_321 - 15_000 + 15_000)
    check(half.seconds == 45L && half.progress * 2 == half.total)
    check(shorter.seconds == 30L && shorter.progress * 3 == shorter.total * 2)
    check(back.progress == half.progress && back.seconds == half.seconds)
    check(RestFrame(original, 105_000).progress == 0)
    check(RestFrame(original, -1).progress == 90)
}
