package com.alheekmah.alheekmahLibrary

import android.app.PendingIntent
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.icu.text.DateFormatSymbols
import android.icu.util.ULocale
import android.os.Build
import android.view.Gravity
import android.view.View
import android.widget.RemoteViews
import com.alheekmah.aqimApp.R

/**
 * يبني ودجت «سجلّ الصلوات» بمقاساتها الثلاثة؛ نظير PrayerLogSmallView وPrayerLogMediumView
 * وPrayerLogLargeView في PrayerLogWidget.swift.
 *
 * [toggle] يعطي لكل صلاة لمستها، أو null في المعاينة فلا تُلمس.
 */
class PrayerLogRenderer(
    private val context: Context,
    private val model: PrayerLogModel,
    private val palette: WidgetPalette,
    private val toggle: ((Int) -> PendingIntent)?,
    private val font: WidgetFont,
    /** أبعاد الودجت، لبائكة التصميم الأندلسي. */
    private val dimensions: ResolvedSize,
) {
    private val pkg = context.packageName
    private val strings = model.strings
    private val text = model.text
    private val art = palette.andalus?.let { AndalusArt(context, palette, it, text.isRtl) }
    private val boxFill = if (art != null) R.drawable.pl_arch_fill else R.drawable.pl_box_fill
    private val boxStroke = if (art != null) R.drawable.pl_arch_stroke else R.drawable.pl_box_stroke

    private companion object {
        const val HIGHLIGHT_ALPHA = 0.18f
        const val TRACK_ALPHA = 0.14f
        const val LOCKED_ALPHA = 0.42f
    }

    fun render(size: WidgetSize): RemoteViews {
        val root = RemoteViews(pkg, R.layout.widget_root)
        root.setInt(R.id.widget_root, "setLayoutDirection",
            if (text.isRtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR)
        paint(root, R.id.widget_bg, "setColorFilter", palette.background)
        palette.applyBackground(root)
        palette.applyBackdrop(root, art, dimensions.takeIf { size == WidgetSize.SMALL })
        val parts = when (size) {
            WidgetSize.SMALL -> small()
            WidgetSize.MEDIUM -> medium()
            WidgetSize.LARGE -> large()
        }
        root.removeAllViews(R.id.widget_content)
        parts.forEach { root.addView(R.id.widget_content, it) }
        root.setInt(R.id.widget_content, "setGravity", Gravity.TOP or Gravity.START)
        root.setContentDescription(R.id.widget_root, "${strings.title}، ${model.countText}")
        return root
    }

    private val heading get() = if (model.isComplete) strings.complete else strings.title

    // MARK: - الصغيرة

    private fun small() = buildList {
        add(label(heading, 13f, palette.secondary))
        add(spacer())
        add(font.part(R.layout.pl_count).apply {
            val (before, after) = strings.countParts
            setTextViewText(R.id.n, strings.number(model.count))
            paint(this, R.id.n, "setTextColor", palette.primary)
            listOf(R.id.b to before, R.id.a to after).forEach { (id, value) ->
                if (value.isEmpty()) setViewVisibility(id, View.GONE)
                else {
                    setTextViewText(id, value)
                    paint(this, id, "setTextColor", palette.secondary)
                }
            }
            setContentDescription(R.id.row, model.countText)
        })
        add(segments())
        add(spacer())
        smallBottom()?.let(::add)
    }

    private fun smallBottom(): RemoteViews? {
        model.smallTarget?.let { index ->
            return font.part(R.layout.pl_pill).apply {
                setTextViewText(R.id.t, "✓  ${strings.prayedButton(model.prayers[index].name)}")
                paint(this, R.id.t, "setTextColor", palette.accent)
                paint(this, R.id.bg, "setColorFilter", palette.accent)
                setContentDescription(R.id.p, model.description(index))
                toggle?.let { setOnClickPendingIntent(R.id.p, it(index)) }
            }
        }
        if (model.isComplete) {
            return if (model.streak > 0) label(strings.streakShort(model.streak), 14f, palette.accent, medium = true) else null
        }
        val next = model.nextIndex ?: return null
        return stack(
            label(strings.next, 12f, palette.secondary),
            label("${model.prayers[next].name} ${model.time(next, true)}", 14f, palette.primary, medium = true),
        )
    }

    private fun segments() = font.part(R.layout.wh_segments).apply {
        for (i in 0 until PrayerLogStore.PRAYER_COUNT) {
            addView(R.id.s, font.part(R.layout.wh_segment).apply {
                if (model.state(i) == SlotState.DONE) fill(this, R.id.i, palette.bar, 1f)
                else fill(this, R.id.i, palette.primary, TRACK_ALPHA)
            })
        }
    }

    // MARK: - المتوسطة

    private fun medium() = listOf(
        font.part(R.layout.wh_footer).apply {
            setTextViewText(R.id.a, heading)
            font.size(this, R.id.a, 15f)
            paint(this, R.id.a, "setTextColor", palette.primary)
            setTextViewText(R.id.b,
                if (model.isComplete && model.streak > 0) strings.streakShort(model.streak) else model.countText)
            paint(this, R.id.b, "setTextColor", palette.accent)
        },
        font.part(R.layout.pl_columns).apply {
            for (i in 0 until PrayerLogStore.PRAYER_COUNT) addView(R.id.r, slot(R.layout.pl_column, i))
        },
    )

    // MARK: - الكبيرة

    /** الصفوف موزّعة على الارتفاع: ودجت أندرويد ٤×٤ أطول من كبيرة iOS، فلا تتكدّس في أعلاها. */
    private fun large() = buildList {
        add(header())
        for (i in 0 until PrayerLogStore.PRAYER_COUNT) {
            add(spacer())
            add(slot(R.layout.pl_row, i))
        }
        add(spacer())
        if (model.config.showWeek) add(week())
    }

    private fun header() = font.part(R.layout.pl_header).apply {
        if (art != null) {
            art.ring(this, R.id.pi, sizeDp = 44f, thicknessDp = 7f, stones = 20,
                value = model.count.toFloat() / PrayerLogStore.PRAYER_COUNT)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            setViewVisibility(R.id.pb, View.VISIBLE)
            setProgressBar(R.id.pb, PrayerLogStore.PRAYER_COUNT, model.count, false)
            tint(this, R.id.pb, "setProgressTintList", palette.accent)
            tint(this, R.id.pb, "setProgressBackgroundTintList", palette.track)
        } else {
            setViewVisibility(R.id.pi, View.VISIBLE)
            setImageViewBitmap(R.id.pi, drawRing(model.count.toFloat() / PrayerLogStore.PRAYER_COUNT))
        }
        setTextViewText(R.id.ti, heading)
        paint(this, R.id.ti, "setTextColor", palette.primary)
        if (model.isComplete) setViewVisibility(R.id.c, View.GONE)
        else {
            setTextViewText(R.id.c, model.countText)
            paint(this, R.id.c, "setTextColor", palette.accent)
        }
        val streak = model.streak
        if (model.config.showWeek && streak > 0) {
            setViewVisibility(R.id.st, View.VISIBLE)
            setTextViewText(R.id.st, strings.streak(streak))
            paint(this, R.id.st, "setTextColor", if (model.isComplete) palette.accent else palette.secondary)
        }
    }

    private fun week() = font.part(R.layout.pl_week).apply {
        setTextViewText(R.id.h, strings.thisWeek)
        paint(this, R.id.h, "setTextColor", palette.secondary)
        val symbols = DateFormatSymbols(ULocale(text.lang))
            .getWeekdays(DateFormatSymbols.STANDALONE, DateFormatSymbols.NARROW)
        val days = model.week
        days.forEachIndexed { offset, day ->
            val count = model.store.count(day)
            val full = count == PrayerLogStore.PRAYER_COUNT
            val isToday = offset == days.lastIndex
            addView(R.id.r, font.part(R.layout.pl_day).apply {
                setTextViewText(R.id.w, symbols.getOrNull(day.dayOfWeek.value % 7 + 1).orEmpty())
                paint(this, R.id.w, "setTextColor", palette.tertiary)
                setTextViewText(R.id.c, strings.number(count))
                when {
                    full -> {
                        setImageViewResource(R.id.bg, R.drawable.pl_box_fill)
                        fill(this, R.id.bg, palette.solid, 1f)
                        paint(this, R.id.c, "setTextColor", palette.onSolid)
                    }
                    isToday -> {
                        setImageViewResource(R.id.bg, R.drawable.pl_box_stroke)
                        fill(this, R.id.bg, palette.accent, 1f)
                        paint(this, R.id.c, "setTextColor", palette.accent)
                    }
                    else -> {
                        setImageViewResource(R.id.bg, R.drawable.pl_box_fill)
                        fill(this, R.id.bg, palette.primary, TRACK_ALPHA * 0.6f)
                        paint(this, R.id.c, "setTextColor", palette.secondary)
                    }
                }
                setContentDescription(R.id.cell, "${text.weekday(day.widgetMillis())}، ${strings.count(count)}")
            })
        }
    }

    // MARK: - خانة الصلاة

    /** عمود المتوسطة أو صف الكبيرة. تُلمس إن دخل وقتها، وإلا تُعرض باهتة بلا لمسة. */
    private fun slot(layout: Int, index: Int) = font.part(layout).apply {
        val state = model.state(index)
        val isRow = layout == R.layout.pl_row
        box(this, state)
        setTextViewText(R.id.n, model.prayers[index].name)
        paint(this, R.id.n, "setTextColor", palette.primary)
        if (model.config.showTimes) {
            setTextViewText(R.id.tm, model.time(index, period = isRow))
            paint(this, R.id.tm, "setTextColor",
                if (!isRow && state == SlotState.CURRENT) palette.accent else if (isRow) palette.tertiary else palette.secondary)
        } else {
            setViewVisibility(R.id.tm, View.GONE)
        }
        if (isRow) {
            setTextViewText(R.id.s, model.stateText(index))
            paint(this, R.id.s, "setTextColor", if (state == SlotState.CURRENT) palette.accent else palette.secondary)
        }
        if (state == SlotState.CURRENT) {
            setViewVisibility(R.id.bg, View.VISIBLE)
            fill(this, R.id.bg, palette.accent, HIGHLIGHT_ALPHA)
        }
        setContentDescription(R.id.cell, model.description(index))
        if (state == SlotState.LOCKED) {
            setFloat(R.id.cell, "setAlpha", LOCKED_ALPHA)
        } else {
            toggle?.let { setOnClickPendingIntent(R.id.cell, it(index)) }
        }
    }

    private fun box(views: RemoteViews, state: SlotState) {
        when (state) {
            SlotState.DONE -> {
                views.setImageViewResource(R.id.bx, boxFill)
                fill(views, R.id.bx, palette.solid, 1f)
                views.setViewVisibility(R.id.ck, View.VISIBLE)
                paint(views, R.id.ck, "setColorFilter", palette.onSolid)
            }
            SlotState.CURRENT -> {
                views.setImageViewResource(R.id.bx, boxStroke)
                fill(views, R.id.bx, palette.accent, 1f)
            }
            SlotState.MISSED, SlotState.LOCKED -> {
                views.setImageViewResource(R.id.bx, boxStroke)
                fill(views, R.id.bx, palette.secondary, 0.7f)
            }
        }
    }

    // MARK: - الأجزاء

    private fun label(value: String, size: Float, tone: Tone, medium: Boolean = false) =
        font.part(if (medium) R.layout.wh_text_medium else R.layout.wh_text).apply {
            setTextViewText(R.id.t, value)
            font.size(this, R.id.t, size)
            paint(this, R.id.t, "setTextColor", tone)
        }

    /** أجزاء متتالية تُضاف كما هي إلى المحتوى العمودي. */
    private fun stack(vararg views: RemoteViews) = font.part(R.layout.pl_stack).apply {
        views.forEach { addView(R.id.s, it) }
    }

    private fun spacer() = font.part(R.layout.wp_spacer)

    private fun px(dp: Float) = (dp * context.resources.displayMetrics.density).toInt().coerceAtLeast(1)

    private fun drawRing(fraction: Float): Bitmap {
        val size = px(44f)
        val stroke = px(5f).toFloat()
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = stroke
            strokeCap = Paint.Cap.ROUND
        }
        val rect = RectF(stroke / 2, stroke / 2, size - stroke / 2, size - stroke / 2)
        paint.color = palette.now(palette.track)
        canvas.drawArc(rect, 0f, 360f, false, paint)
        if (fraction > 0) {
            paint.color = palette.now(palette.accent)
            canvas.drawArc(rect, -90f, 360f * fraction, false, paint)
        }
        return bitmap
    }

    // MARK: - الألوان (كما في WidgetRenderer)

    private fun paint(views: RemoteViews, id: Int, method: String, tone: Tone) {
        if (palette.followsSystem && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setColorInt(id, method, tone.day, tone.night)
        } else {
            views.setInt(id, method, palette.now(tone))
        }
    }

    /** setColorFilter يخلط اللون الشفاف مع الأبيض، فيُلوَّن باللون المعتم وتوضع الشفافية على الصورة. */
    private fun fill(views: RemoteViews, id: Int, tone: Tone, alpha: Float) {
        paint(views, id, "setColorFilter", tone)
        views.setInt(id, "setImageAlpha", (alpha * 255).toInt())
    }

    private fun tint(views: RemoteViews, id: Int, method: String, tone: Tone) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        views.setColorStateList(id, method, ColorStateList.valueOf(tone.day), ColorStateList.valueOf(tone.night))
    }
}
