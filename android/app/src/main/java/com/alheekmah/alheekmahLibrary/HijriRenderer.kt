package com.alheekmah.alheekmahLibrary

import android.content.Context
import android.icu.text.DateFormatSymbols
import android.icu.util.ULocale
import android.os.Build
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.RemoteViews
import com.alheekmah.aqimApp.R
import java.time.LocalDate

/** ما يُكتب عن المناسبة في الودجت؛ نظير `OccasionLine` في HijriWidget.swift. */
sealed class OccasionLine {
    data class Day(val occasion: Occasion) : OccasionLine()
    data class Season(val occasion: Occasion, val index: Int) : OccasionLine()
    data class Upcoming(val next: HijriState.Upcoming) : OccasionLine()
    object None : OccasionLine()

    companion object {
        fun of(state: HijriState, enabled: Boolean): OccasionLine {
            if (!enabled) return None
            val current = state.current
            return when {
                current != null && current.isSeason -> Season(current, current.dayIndex(state.hijri))
                current != null -> Day(current)
                state.next != null -> Upcoming(state.next)
                else -> None
            }
        }
    }
}

/**
 * يبني ودجت «التاريخ الهجري» بمقاساتها الثلاثة. نظير HijriSmallView وHijriMediumView
 * وHijriLargeView في HijriWidget.swift؛ وأندرويد لا شاشة قفل له.
 */
class HijriRenderer(
    private val context: Context,
    private val state: HijriState,
    private val strings: HijriStrings,
    private val text: WidgetText,
    private val palette: WidgetPalette,
    private val config: HijriConfig,
) {
    private val pkg = context.packageName
    private val line = OccasionLine.of(state, config.showOccasion)

    private companion object {
        const val HIGHLIGHT_ALPHA = 0.18f
        const val TRACK_ALPHA = 0.14f
    }

    private val dayNumber get() = strings.number(state.hijri.day)
    private val monthYear get() = formatHijriMonthYear(state, text)
    private val hijriFull get() = "$dayNumber $monthYear"

    /** «الاثنين ١٤ ديسمبر»، أو اليوم وحده إن أُخفي الميلادي. */
    private fun dateLine(date: LocalDate): String {
        val millis = date.widgetMillis()
        return if (config.showGregorian) "${text.weekday(millis)} ${text.gregorianDayMonth(millis)}" else text.weekday(millis)
    }

    /** ما يلي المناسبة الجارية: «عيد الأضحى غداً». */
    private val afterCurrent: String? get() = state.next?.let(strings::upcoming)

    fun render(size: WidgetSize): RemoteViews {
        val root = RemoteViews(pkg, R.layout.widget_root)
        root.setInt(R.id.widget_root, "setLayoutDirection",
            if (text.isRtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR)
        paint(root, R.id.widget_bg, "setColorFilter", palette.background)
        root.setInt(R.id.widget_bg, "setImageAlpha",
            if (palette.clearBackground) (WidgetPalette.CLEAR_ALPHA * 255).toInt() else 255)
        val parts = when (size) {
            WidgetSize.SMALL -> small()
            WidgetSize.MEDIUM -> medium()
            WidgetSize.LARGE -> large()
        }
        root.removeAllViews(R.id.widget_content)
        parts.forEach { root.addView(R.id.widget_content, it) }
        root.setInt(R.id.widget_content, "setGravity", Gravity.TOP or Gravity.START)
        root.setContentDescription(R.id.widget_root, listOfNotNull(hijriFull, dateLine(state.date), describeLine()).joinToString("، "))
        return root
    }

    // MARK: - الصغيرة

    private fun small() = buildList {
        add(when (val l = line) {
            is OccasionLine.Day -> label(strings.today, 13f, palette.secondary)
            is OccasionLine.Season ->
                if (l.occasion.fixedLength != null || l.occasion == Occasion.LAST_TEN) {
                    label(strings.name(l.occasion), 13f, palette.accent, medium = true)
                } else label(dateLine(state.date), 13f, palette.secondary)
            else -> label(dateLine(state.date), 13f, palette.secondary)
        })
        add(spacer())
        val l = line
        if (l is OccasionLine.Day) {
            add(label(strings.name(l.occasion), 26f, palette.accent, medium = true, lines = 2))
        } else {
            add(label(dayNumber, 42f, palette.primary, medium = true))
            add(label(monthYear, 16f, palette.primary, medium = true))
        }
        add(spacer())
        when (l) {
            is OccasionLine.Day -> add(label(hijriFull, 13f, palette.secondary))
            is OccasionLine.Season -> {
                val total = l.occasion.fixedLength
                if (total != null) add(segments(l.index, total))
                else state.next?.let { add(label(strings.upcoming(it), 13f, palette.accent, medium = true, lines = 2)) }
            }
            is OccasionLine.Upcoming ->
                add(label(strings.upcoming(l.next), 13f, palette.accent, medium = true, lines = 2))
            OccasionLine.None ->
                if (config.showGregorian) add(label(text.gregorianDayMonth(state.date.widgetMillis()), 13f, palette.tertiary))
        }
    }

    // MARK: - المتوسطة

    private fun medium(): List<RemoteViews> {
        val view = RemoteViews(pkg, R.layout.wh_medium)
        fill(view, R.id.div, palette.primary, TRACK_ALPHA)
        listOf(
            label(dayNumber, 42f, palette.primary, medium = true, center = true),
            label(monthYear, 15f, palette.primary, medium = true, center = true),
            label(dateLine(state.date), 12f, palette.secondary, center = true, top = 2),
        ).forEach { view.addView(R.id.date, it) }
        side().forEach { view.addView(R.id.side, it) }
        return listOf(view)
    }

    private fun side(): List<RemoteViews> = when (val l = line) {
        is OccasionLine.Day -> listOfNotNull(
            label(strings.today, 12f, palette.secondary),
            label(strings.name(l.occasion), 24f, palette.accent, medium = true, lines = 2, top = 2),
            afterCurrent?.let { label(it, 14f, palette.secondary, top = 4) },
        )
        is OccasionLine.Season -> buildList {
            add(label(strings.name(l.occasion), 20f, palette.primary, medium = true))
            val total = l.occasion.fixedLength
            if (total != null) {
                add(label(strings.dayOf(l.index, total), 13f, palette.secondary, top = 2))
                add(segments(l.index, total))
            } else {
                add(label(strings.dayIn(l.index, l.occasion), 13f, palette.secondary, top = 2))
            }
            afterCurrent?.let { add(label(it, 14f, palette.accent, medium = true, top = 4)) }
        }
        is OccasionLine.Upcoming -> listOf(
            label(strings.nextOccasion, 12f, palette.secondary),
            label(strings.name(l.next.occasion), 22f, palette.primary, medium = true, top = 2),
            label(strings.relative(l.next.days), if (l.next.days == 1) 19f else 16f, palette.accent, medium = true, top = 2),
            label(dateLine(l.next.date), 12f, palette.tertiary, top = 4),
        )
        OccasionLine.None -> listOfNotNull(
            label(text.weekday(state.date.widgetMillis()), 12f, palette.secondary),
            if (config.showGregorian) label(formatGregorianFull(state.date, text), 18f, palette.primary, medium = true, lines = 2, top = 2)
            else null,
        )
    }

    // MARK: - الكبيرة

    private fun large() = buildList {
        add(header())
        add(weekdays())
        add(grid())
        footer()?.let { (leading, trailing) ->
            add(RemoteViews(pkg, R.layout.wp_divider).apply { fill(this, R.id.d, palette.primary, TRACK_ALPHA) })
            add(RemoteViews(pkg, R.layout.wh_footer).apply {
                setTextViewText(R.id.a, leading)
                setTextViewText(R.id.b, trailing)
                paint(this, R.id.a, "setTextColor", palette.primary)
                paint(this, R.id.b, "setTextColor", palette.accent)
            })
        }
    }

    private fun header() = RemoteViews(pkg, R.layout.wh_footer).apply {
        setTextViewText(R.id.a, monthYear)
        setTextViewTextSize(R.id.a, TypedValue.COMPLEX_UNIT_SP, 20f)
        paint(this, R.id.a, "setTextColor", palette.primary)
        if (config.showGregorian) {
            setTextViewText(R.id.b, formatGregorianSpan(state, text))
            setTextViewTextSize(R.id.b, TypedValue.COMPLEX_UNIT_SP, 12f)
            paint(this, R.id.b, "setTextColor", palette.tertiary)
        } else {
            setViewVisibility(R.id.b, View.GONE)
        }
    }

    /** أول يوم في الأسبوع حسب إعداد المنطقة في الجهاز (١ الأحد). */
    private val firstWeekday = java.util.Calendar.getInstance().firstDayOfWeek

    private fun weekdayIndex(date: LocalDate) = date.dayOfWeek.value % 7 + 1

    private fun weekdays() = RemoteViews(pkg, R.layout.wh_week_row).apply {
        val symbols = DateFormatSymbols(ULocale(text.lang))
            .getWeekdays(DateFormatSymbols.STANDALONE, DateFormatSymbols.NARROW)
        for (i in 0 until 7) {
            val day = (firstWeekday - 1 + i) % 7 + 1
            addView(R.id.r, RemoteViews(pkg, R.layout.wh_weekday).apply {
                setTextViewText(R.id.t, symbols.getOrNull(day).orEmpty())
                paint(this, R.id.t, "setTextColor", palette.tertiary)
            })
        }
    }

    private fun grid() = RemoteViews(pkg, R.layout.wh_grid).apply {
        val blanks = (weekdayIndex(state.monthStart) - firstWeekday + 7) % 7
        val cells: List<Int?> = List(blanks) { null } + (1..state.monthLength).toList()
        cells.chunked(7).forEach { week ->
            val row = RemoteViews(pkg, R.layout.wh_grid_row)
            (week + List(7 - week.size) { null }).forEach { row.addView(R.id.r, cell(it)) }
            addView(R.id.g, row)
        }
    }

    private fun cell(day: Int?) = RemoteViews(pkg, R.layout.wh_cell).apply {
        if (day == null) {
            setViewVisibility(R.id.d, View.GONE)
            setViewVisibility(R.id.g, View.GONE)
            return@apply
        }
        val isToday = day == state.hijri.day
        val occasion = state.occasion(day)
        val marked = !isToday && config.showOccasion && occasion != null && !occasion.isSeason
        val gregorian = state.gregorian(day)
        setTextViewText(R.id.d, strings.number(day))
        paint(this, R.id.d, "setTextColor", if (isToday) palette.background else palette.primary)
        if (config.showGregorian) {
            setTextViewText(R.id.g, strings.number(gregorian.dayOfMonth))
            paint(this, R.id.g, "setTextColor",
                if (isToday) palette.background.withAlpha(0.72f) else palette.tertiary)
        } else {
            setViewVisibility(R.id.g, View.GONE)
        }
        if (isToday || marked) {
            setViewVisibility(R.id.bg, View.VISIBLE)
            fill(this, R.id.bg, palette.accent, if (isToday) 1f else HIGHLIGHT_ALPHA)
        }
        val description = buildString {
            append(strings.number(day))
            if (occasion != null && config.showOccasion) append("، ").append(strings.name(occasion))
            if (isToday) append("، ").append(strings.today)
        }
        setContentDescription(R.id.cell, description)
    }

    private fun footer(): Pair<String, String>? = when (val l = line) {
        is OccasionLine.Day -> strings.name(l.occasion) to strings.today
        is OccasionLine.Season -> strings.name(l.occasion) to strings.dayInSeason(l.index, l.occasion)
        is OccasionLine.Upcoming ->
            "${strings.nextOccasion}: ${strings.name(l.next.occasion)}" to strings.relative(l.next.days)
        OccasionLine.None -> null
    }

    private fun describeLine(): String? = when (val l = line) {
        is OccasionLine.Day -> strings.name(l.occasion)
        is OccasionLine.Season -> "${strings.name(l.occasion)}، ${strings.dayInSeason(l.index, l.occasion)}"
        is OccasionLine.Upcoming -> strings.upcoming(l.next)
        OccasionLine.None -> null
    }

    // MARK: - الأجزاء

    private fun label(
        value: String,
        size: Float,
        tone: Tone,
        medium: Boolean = false,
        lines: Int = 1,
        center: Boolean = false,
        top: Int = 0,
    ) = RemoteViews(pkg, when {
        center && medium -> R.layout.wh_text_medium_center
        center -> R.layout.wh_text_center
        medium -> R.layout.wh_text_medium
        else -> R.layout.wh_text
    }).apply {
        setTextViewText(R.id.t, value)
        setTextViewTextSize(R.id.t, TypedValue.COMPLEX_UNIT_SP, size)
        paint(this, R.id.t, "setTextColor", tone)
        if (lines != 1) setInt(R.id.t, "setMaxLines", lines)
        if (top > 0) setViewPadding(R.id.t, 0, px(top), 0, 0)
    }

    private fun spacer() = RemoteViews(pkg, R.layout.wp_spacer)

    private fun segments(done: Int, total: Int) = RemoteViews(pkg, R.layout.wh_segments).apply {
        for (i in 0 until total) {
            addView(R.id.s, RemoteViews(pkg, R.layout.wh_segment).apply {
                if (i < done) fill(this, R.id.i, palette.accent, 1f)
                else fill(this, R.id.i, palette.primary, TRACK_ALPHA)
            })
        }
        setContentDescription(R.id.s, strings.dayOf(done, total))
    }

    private fun px(dp: Int) = (dp * context.resources.displayMetrics.density).toInt()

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
}
