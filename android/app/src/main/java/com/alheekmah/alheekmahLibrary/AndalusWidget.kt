package com.alheekmah.alheekmahLibrary

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.drawable.Icon
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import com.alheekmah.aqimApp.R
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/** ألوان التصميم الأندلسي؛ نظير `AndalusPaint` في WidgetTheme.swift. */
class AndalusTones(
    /** الحجر الممتلئ والحجر الفاتح بعده. */
    val coral: Tone,
    val coralStone: Tone,
    /** الخانة المميّزة وما يُكتب فوقها. */
    val solid: Tone,
    val onSolid: Tone,
    /** حجارة العقد الصامتة وما بينها، وفتحة الباب وتيجان الأعمدة. */
    val stone: Tone,
    val ring: Tone,
    val door: Tone,
    val capital: Tone,
    /** أعلى تدرّج الأرضية، والبائكة الخافتة فيها. */
    val sky: Tone,
    val arcade: Tone,
) {
    companion object {
        /** خلفية، وأساسي، وثانوي، وما مضى، وتمييز: بترتيب `WidgetPalette`. */
        val light = listOf(0xFFF9F4F2, 0xFF17130F, 0xFF62544D, 0xFF75665E, 0xFFB83013).map { it.toInt() }
        val dark = listOf(0xFF101A20, 0xFFFFFFFF, 0xFFAEBFC6, 0xFF8FA2AA, 0xFFFF9A7D).map { it.toInt() }

        /** [tone] يختار نسختي اللون أو إحداهما حسب المظهر. */
        fun make(tone: (day: Int, night: Int) -> Tone): AndalusTones {
            fun t(day: Long, night: Long = day) = tone(day.toInt(), night.toInt())
            return AndalusTones(
                coral = t(0xFFFF5C3C), coralStone = t(0xFFFFD3C6),
                solid = t(0xFFFF6A4A), onSolid = t(0xFF1B0904),
                stone = t(0xFFF3DDD2, 0xFF33454F), ring = t(0xFFFFFBF9, 0xFF22323C),
                door = t(0xFFFFFFFF, 0xFF1C2A33), capital = t(0xFFE4C5B6, 0xFF4A5F6A),
                sky = t(0xFFFFE3D6, 0xFF0E3640), arcade = t(0xFFF6E3DA, 0xFF18272F),
            )
        }
    }
}

/**
 * رسوم التصميم الأندلسي صوراً: شريط الحجارة وحلقتها، والباب، والبائكة. نظير AndalusWidgetViews.swift.
 * RemoteViews لا ترسم أشكالاً، فتُرسم هنا بأبعاد مكانها.
 */
class AndalusArt(
    private val context: Context,
    private val palette: WidgetPalette,
    private val tones: AndalusTones,
    private val isRtl: Boolean,
) {
    private companion object {
        /** ما ينغلق من الدائرة تحت مركزها حتى فتحة العقد، بالراديان. */
        const val CLOSE = 0.603f
        const val HALF_TURN = PI.toFloat()
        /** سماكة حجارة الباب من نصف قطره. */
        const val BAND = 0.16f
        const val DEGREES = 180f / HALF_TURN
    }

    private val density = context.resources.displayMetrics.density

    private fun px(dp: Float) = (dp * density).roundToInt().coerceAtLeast(1)

    /** نسخة النهار ونسخة الليل، فيبدّل المشغّل بينهما كما يبدّل الألوان (أندرويد ١٢ فأحدث). */
    private fun put(views: RemoteViews, id: Int, draw: (pick: (Tone) -> Int) -> Bitmap) {
        views.setViewVisibility(id, View.VISIBLE)
        if (palette.followsSystem && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setIcon(id, "setImageIcon",
                Icon.createWithBitmap(draw { it.day }), Icon.createWithBitmap(draw { it.night }))
        } else {
            views.setImageViewBitmap(id, draw(palette::now))
        }
    }

    private fun image(width: Int, height: Int, draw: Canvas.() -> Unit): Bitmap =
        Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888).also { Canvas(it).draw() }

    private fun fraction(value: Float) = if (value.isFinite()) value.coerceIn(0f, 1f) else 0f

    /** شريط حجارة متعاقبة يمتلئ من بداية السطر. */
    fun bar(views: RemoteViews, id: Int, widthDp: Float, value: Float) = put(views, id) { pick ->
        val w = px(widthDp)
        val h = px(9f)
        image(w, h) {
            if (isRtl) scale(-1f, 1f, w / 2f, 0f)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            val bar = RectF(0f, 0f, w.toFloat(), h.toFloat())
            val round = h / 2f
            paint.color = pick(palette.track)
            drawRoundRect(bar, round, round, paint)
            val end = w * fraction(value)
            if (end <= 0f) return@image
            // الحجارة في صورة وحدها، ثم تُستعمل حشواً: فتبقى الحواف المستديرة ناعمة.
            val stone = px(8f).toFloat()
            val stones = image(px(8f) * 2, h) {
                val p = Paint()
                p.color = pick(tones.coral)
                drawRect(0f, 0f, stone, h.toFloat(), p)
                p.color = pick(tones.coralStone)
                drawRect(stone, 0f, stone * 2, h.toFloat(), p)
            }
            // شفافية الطلاء تسري على الحشو، والمسار نصف شفاف.
            paint.alpha = 255
            paint.shader = BitmapShader(stones, Shader.TileMode.REPEAT, Shader.TileMode.CLAMP)
            val shape = Path().apply { addRoundRect(bar, round, round, Path.Direction.CW) }
            val filled = Path().apply {
                addRoundRect(RectF(0f, 0f, end, h.toFloat()), 3f * density, 3f * density, Path.Direction.CW)
            }
            shape.op(filled, Path.Op.INTERSECT)
            drawPath(shape, paint)
        }
    }

    /** حلقة حجارة تمتلئ مع عقارب الساعة من الأعلى. */
    fun ring(views: RemoteViews, id: Int, sizeDp: Float, thicknessDp: Float, stones: Int, value: Float) =
        put(views, id) { pick ->
            val size = px(sizeDp)
            val thickness = thicknessDp * density
            image(size, size) {
                stones(size / 2f, size / 2f, (size - thickness) / 2, thickness,
                    -HALF_TURN / 2, 2 * HALF_TURN, stones, value, pick)
            }
        }

    /** باب بعقد نعل الفرس: حجارة العقد شريط الوقت، والنص في فتحته. */
    fun door(views: RemoteViews, id: Int, widthDp: Float, heightDp: Float, value: Float) = put(views, id) { pick ->
        val w = px(widthDp).toFloat()
        val h = px(heightDp).toFloat()
        image(w.toInt(), h.toInt()) {
            if (isRtl) scale(-1f, 1f, w / 2, 0f)
            val outer = min(w / 2, h / 1.72f)
            val thickness = outer * BAND
            val inner = outer - thickness
            val cx = w / 2
            val spring = outer + inner * sin(CLOSE)
            val half = inner * cos(CLOSE)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)

            paint.color = pick(tones.door)
            drawPath(archPath(cx, outer, inner + 0.5f, half, h), paint)
            for (side in listOf(-1, 1)) {
                val x = cx + side * half
                paint.color = pick(tones.stone)
                val shaft = if (side < 0) x - thickness * 0.8f else x
                drawRect(shaft, spring, shaft + thickness * 0.8f, h, paint)
                paint.color = pick(tones.capital)
                val cap = if (side < 0) x - thickness * 1.15f else x - thickness * 0.1f
                val top = spring + thickness * 0.35f
                drawRoundRect(RectF(cap, top, cap + thickness * 1.25f, top + thickness * 0.5f),
                    1.5f * density, 1.5f * density, paint)
            }
            stones(cx, outer, outer - thickness / 2, thickness,
                HALF_TURN - CLOSE, HALF_TURN + 2 * CLOSE, 19, value, pick)
        }
    }

    /** بائكة خافتة في أسفل الأرضية، تتلاشى إلى الأعلى وتتبع زوايا الودجت. */
    fun arcade(views: RemoteViews, id: Int, widthDp: Int, heightDp: Int) = put(views, id) { pick ->
        val w = px(widthDp.toFloat()).toFloat()
        val h = px(heightDp.toFloat()).toFloat()
        image(w.toInt(), h.toInt()) {
            val height = h * 0.62f
            val top = h - height
            val count = max(3, (w / (height * 0.82f)).roundToInt())
            val bay = w / count
            val radius = context.resources.getDimension(R.dimen.widget_radius)
            val wall = Path().apply { addRect(0f, top, w, h, Path.Direction.CW) }
            wall.op(Path().apply { addRoundRect(RectF(0f, 0f, w, h), radius, radius, Path.Direction.CW) }, Path.Op.INTERSECT)
            for (i in 0 until count) {
                val r = bay * 0.41f
                wall.op(archPath(bay * (i + 0.5f), top + bay * 0.13f + r, r, r * 14 / 17, h + 1), Path.Op.DIFFERENCE)
            }
            val color = pick(tones.arcade)
            drawPath(wall, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(0f, top, 0f, h - height * 0.55f, color and 0x00FFFFFF, color, Shader.TileMode.CLAMP)
            })
        }
    }

    /** دائرة العقد ثم جانباه إلى [bottom]. */
    private fun archPath(cx: Float, cy: Float, radius: Float, half: Float, bottom: Float) = Path().apply {
        moveTo(cx - half, bottom)
        arcTo(RectF(cx - radius, cy - radius, cx + radius, cy + radius),
            (HALF_TURN - CLOSE) * DEGREES, (HALF_TURN + 2 * CLOSE) * DEGREES)
        lineTo(cx + half, bottom)
        close()
    }

    private fun Canvas.stones(
        cx: Float, cy: Float, radius: Float, thickness: Float,
        start: Float, sweep: Float, count: Int, value: Float, pick: (Tone) -> Int,
    ) {
        val rect = RectF(cx - radius, cy - radius, cx + radius, cy + radius)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = thickness
        }
        fun arc(from: Float, to: Float, tone: Tone) {
            paint.color = pick(tone)
            drawArc(rect, (start + from) * DEGREES, (to - from) * DEGREES, false, paint)
        }
        arc(0f, sweep, tones.ring)
        val step = sweep / count
        for (i in 0 until count step 2) arc(i * step, (i + 1) * step, tones.stone)
        val done = sweep * fraction(value)
        var i = 0
        while (i * step < done) {
            arc(i * step, min((i + 1) * step, done), if (i % 2 == 0) tones.coral else tones.coralStone)
            i++
        }
    }
}
