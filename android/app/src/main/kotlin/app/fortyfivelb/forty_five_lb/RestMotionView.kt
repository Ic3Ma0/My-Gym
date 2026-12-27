package app.fortyfivelb.forty_five_lb

import android.app.Notification
import android.content.Context
import android.graphics.*
import android.os.PowerManager
import android.provider.Settings
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import kotlin.math.*

/** The platform advances the poses locally. Only the clock's whole-second
 * changes (or explicit controls) recompose the position of the track. */
internal object RestMotionView {
    private val slots = intArrayOf(
        R.id.pose0, R.id.pose1, R.id.pose2, R.id.pose3, R.id.pose4, R.id.pose5,
        R.id.pose6, R.id.pose7, R.id.pose8, R.id.pose9, R.id.pose10, R.id.pose11,
        R.id.pose12, R.id.pose13, R.id.pose14, R.id.pose15, R.id.pose16, R.id.pose17,
        R.id.pose18, R.id.pose19, R.id.pose20, R.id.pose21, R.id.pose22, R.id.pose23
    )
    private val extents = floatArrayOf(18f, 15f, 14f, 27f, 27f, 21f, 17f, 0f, 16f)
    private const val GOLD = 0xffedc982.toInt()
    private const val DIM = 0xff575b62.toInt()
    private var poses: Bitmap? = null

    private fun draw(c: Context, id: Int, progress: Float, pose: Int): Bitmap {
        val h = 48f
        val w = 324f
        val out = Bitmap.createBitmap(432, 64, Bitmap.Config.RGB_565)
        val canvas = Canvas(out)
        canvas.drawColor(0xff2b2d31.toInt())
        canvas.scale(432f / w, 432f / w)
        val ink = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        val pad = if (id == 8) 16f else 2f
        val edge = pad + (w - 2 * pad) * progress
        val y = if (id in 2..5) 40f else 24f
        if (id == 7) {
            val count = ((w - 2 * pad) / 6).toInt()
            val pitch = (w - 2 * pad) / count
            val lift = 5.5 - 1.5 * cos(2 * PI * pose / RestMotion.FRAMES)
            val path = Path()
            for (k in 0 until count) {
                val delta = k - progress * count
                val height = ((if (k % 5 == 0) 8 else 5) + exp(-delta * delta / 4) * lift).toFloat()
                val x = pad + k * pitch
                path.rewind()
                path.moveTo(x, y + height)
                path.lineTo(x + 3.5f, y + height)
                path.lineTo(x + 7, y - height)
                path.lineTo(x + 3.5f, y - height)
                path.close()
                ink.color = if (delta < 0) GOLD else DIM
                canvas.drawPath(path, ink)
            }
            return out
        }
        val half = if (id == 8) 2.5f else 1.5f
        fun track(start: Float, end: Float, color: Int) {
            ink.color = color
            canvas.drawRoundRect(start, y - half, end, y + half, 2f, 2f, ink)
        }
        track(pad, w - pad, DIM)
        if (id == 8) track(edge, w - pad, GOLD) else track(pad, edge, GOLD)
        val atlas = poses ?: BitmapFactory.decodeResource(c.resources, R.drawable.rest_poses,
            BitmapFactory.Options().apply { inScaled = false }).also { poses = it }
        val margin = extents[id]
        val x = edge.coerceIn(margin, w - margin)
        canvas.drawBitmap(atlas, Rect(pose * 120, id * 96, pose * 120 + 120, id * 96 + 96),
            RectF(x - 30, 0f, x + 30, h), ink)
        return out
    }

    fun bind(c: Context, b: Notification.Builder, state: JSONObject, frame: RestFrame,
             paused: Boolean, time: String, action: android.app.PendingIntent?) {
        val id = RestMotion.read(c)
        val config = c.resources.configuration
        // Bound only the fixed SystemUI rows, which cannot wrap on narrow phones.
        fun RemoteViews.fit(view: Int, size: Int, max: Int) {
            setTextViewTextSize(view, TypedValue.COMPLEX_UNIT_DIP,
                (size * config.fontScale).coerceAtMost(max.toFloat()))
        }
        fun panel(layout: Int) = RemoteViews(c.packageName, layout).apply {
            fit(R.id.rest_title, 15, 17)
            fit(R.id.rest_clock, 16, 18)
            setTextViewText(R.id.rest_title, if (paused) "休息已暂停" else "组间休息")
            // SystemUI chronometers continue below zero if delivery stalls.
            // Render the same bounded frame as the progress bar instead.
            setTextViewText(R.id.rest_clock, time)
            setViewVisibility(R.id.set_log, if (action == null) View.GONE else View.VISIBLE)
            setOnClickPendingIntent(R.id.set_log, action)
            if (layout == R.layout.rest_compact) return@apply
            val max = if (config.screenWidthDp < 360) 12 else 16
            for (view in intArrayOf(R.id.rest_minus, R.id.rest_plus, R.id.rest_toggle, R.id.rest_skip)) {
                fit(view, 14, max)
            }
            setTextViewText(R.id.rest_toggle, if (paused) "继续" else "暂停")
            setOnClickPendingIntent(R.id.rest_toggle, RestReminder.action(c, state, if (paused) "resume" else "pause"))
            setOnClickPendingIntent(R.id.rest_minus, RestReminder.action(c, state, "subtract"))
            setOnClickPendingIntent(R.id.rest_plus, RestReminder.action(c, state, "add"))
            setOnClickPendingIntent(R.id.rest_skip, RestReminder.action(c, state, "skip"))
        }
        // SystemUI only exposes three standard actions. Keep its compact
        // template and use native widgets with all four controls when open.
        if (id == RestMotion.ORIGINAL) {
            if (action != null) {
                b.setStyle(Notification.DecoratedCustomViewStyle())
                b.setCustomContentView(SetControl.view(c, action, if (paused) "暂停  $time" else "休息  $time"))
            } else b.setProgress(frame.total, frame.progress, false)
            b.setCustomBigContentView(panel(R.layout.rest_original).apply {
                setProgressBar(R.id.rest_progress, frame.total, frame.progress, false)
            })
            return
        }
        val ratio = frame.progress.toFloat() / frame.total
        val power = c.getSystemService(PowerManager::class.java)
        val animate = RestMotion.animate(paused, power.isInteractive, power.isPowerSaveMode,
            Settings.Global.getFloat(c.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f))
        // Start the local loop at the current phase, even if SystemUI recreates
        // the view on each tick. Hosts that only show slot zero still change pose.
        val phase = RestMotion.phase(frame.left)
        val frames = mutableMapOf<Int, Bitmap>()
        fun bitmap(pose: Int) = frames.getOrPut(pose) { draw(c, id, ratio, pose) }
        fun animatedPanel(layout: Int) = panel(layout).apply {
            setViewVisibility(R.id.rest_still, if (animate) View.GONE else View.VISIBLE)
            setViewVisibility(R.id.rest_flip, if (animate) View.VISIBLE else View.GONE)
            if (animate) {
                slots.forEachIndexed { index, slot ->
                    setImageViewBitmap(slot, bitmap(RestMotion.pose(id, phase + index)))
                }
                setDisplayedChild(R.id.rest_flip, 0)
            } else {
                setImageViewBitmap(R.id.rest_still, bitmap(0))
            }
        }
        b.setStyle(Notification.DecoratedCustomViewStyle())
        b.setCustomContentView(animatedPanel(R.layout.rest_compact))
        b.setCustomBigContentView(animatedPanel(R.layout.rest_expanded))
    }
}
