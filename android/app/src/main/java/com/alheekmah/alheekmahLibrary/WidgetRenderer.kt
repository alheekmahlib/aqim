package com.alheekmah.alheekmahLibrary

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.os.Build
import android.os.SystemClock
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.RemoteViews
import com.alheekmah.aqimApp.R

/**
 * يبني واجهة ودجت الصلاة من أجزاء wp_* حسب المقاس ونمط العرض.
 * الأنماط نظيرة لـ PrayerWidgetEntryView.swift، و«مخصّص» نظير CustomWidgetViews.swift.
 */
class WidgetRenderer(
    private val context: Context,
    private val schedule: PrayerSchedule,
    private val palette: WidgetPalette,
    private val text: WidgetText,
    private val content: WidgetContent,
    private val config: InstanceConfig,
    /** عرض المحتوى بعد الحواف، لرسم الشريط صورةً قبل أندرويد ١٢. */
    private val contentWidthDp: Int,
) {
    private val pkg = context.packageName

    private companion object {
        const val HIGHLIGHT_ALPHA = 0.18f
        /** شارة «العشر الأواخر» أصغر من الخانات، فخلفيتها أوضح قليلاً لتُقرأ شارةً لا نصاً ملوّناً. */
        const val CHIP_ALPHA = 0.26f
        const val TRACK_ALPHA = 0.14f
    }
    private val next = schedule.next

    /** الموعد الأبرز: الصلاة القادمة، أو الإفطار والسحور في وضع رمضان. */
    private val head = schedule.headline
    private val headTime = schedule.headlineTime(text)
    private val ramadanLabel = schedule.ramadanLabel
    private val isSuhoor = schedule.ramadan?.window == RamadanWindow.NIGHT

    fun render(size: WidgetSize): RemoteViews {
        val root = RemoteViews(pkg, R.layout.widget_root)
        root.setInt(R.id.widget_root, "setLayoutDirection",
            if (text.isRtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR)
        paint(root, R.id.widget_bg, "setColorFilter", palette.background)
        root.setInt(R.id.widget_bg, "setImageAlpha", if (palette.clearBackground) (WidgetPalette.CLEAR_ALPHA * 255).toInt() else 255)

        var centered = false
        val parts: List<RemoteViews> = when (config.style) {
            WidgetStyle.CUSTOM -> {
                val layout = content.layout(size)
                when (size) {
                    WidgetSize.SMALL -> customSmall(layout)
                    WidgetSize.MEDIUM -> {
                        centered = layout.items.none { it.isBlock }
                        customMedium(layout)
                    }
                    WidgetSize.LARGE -> customLarge(layout)
                }
            }
            else -> when (size) {
                WidgetSize.SMALL -> when (config.style) {
                    // في رمضان يغني الإفطار والسحور عن نمط الفجر.
                    WidgetStyle.FAJR -> if (schedule.ramadan != null) smallStandard() else smallFajr()
                    WidgetStyle.MINIMAL -> smallMinimal()
                    WidgetStyle.COUNTDOWN -> smallCountdown()
                    else -> smallStandard()
                }
                WidgetSize.MEDIUM -> when (config.style) {
                    WidgetStyle.MINIMAL -> mediumMinimal()
                    WidgetStyle.COUNTDOWN -> mediumCountdown()
                    else -> mediumStandard()
                }
                WidgetSize.LARGE -> large()
            }
        }
        // المشغّل يعيد تطبيق الواجهة على العرض القائم؛ دون التفريغ تتراكم الأجزاء.
        root.removeAllViews(R.id.widget_content)
        parts.forEach { root.addView(R.id.widget_content, it) }
        root.setInt(R.id.widget_content, "setGravity",
            if (centered) Gravity.CENTER_VERTICAL else Gravity.TOP or Gravity.START)
        return root
    }

    // MARK: - الأنماط الجاهزة

    private fun smallStandard() = buildList {
        add(headLabel())
        add(spacer())
        add(title(Title.L, head.name))
        add(body(headTime))
        add(spacer())
        if (config.showCountdown) {
            add(timer(Timer.S, head.time, prefixed = true))
            add(gap())
        }
        add(bar(schedule.progress))
    }

    private fun smallFajr() = buildList {
        val fajr = schedule.fajr
        val fajrTime = schedule.nextFajrTime
        add(label(PrayerKind.FAJR.icon, "${fajr.name} ${text.time(fajrTime)}"))
        add(spacer())
        add(ring(schedule.nightProgress,
            countdownTo = if (config.showCountdown) schedule.nextFajrTime else null,
            centerText = text.time(fajrTime, period = false)))
        add(spacer())
        schedule.lastThird?.let {
            add(captionCenter("${it.name} ${text.time(it.time)}",
                if (schedule.isInLastThird) palette.accent else palette.secondary))
        }
    }

    private fun smallMinimal() = buildList {
        add(ramadanLabel?.let { label(R.drawable.ic_w_moon, it) } ?: icon(next.kind.icon))
        add(spacer())
        add(title(Title.XL, head.name))
        add(headTimeLarge())
    }

    private fun smallCountdown() = buildList {
        add(caption("${head.name} $headTime"))
        ramadanLabel?.let { add(caption(it, palette.tertiary)) }
        add(spacer())
        add(timer(Timer.L, head.time))
        add(spacer())
        add(bar(schedule.progress))
    }

    private fun mediumStandard() = buildList {
        add(split(
            left = listOf(title(Title.M, head.name), body(headTime)),
            right = if (config.showCountdown) listOf(timer(Timer.S, head.time, prefixed = true, end = true)) else emptyList(),
        ))
        add(spacer())
        add(ramadanLabel?.let { barLabel(it, schedule.lastTenLabel, schedule.progress) } ?: bar(schedule.progress))
        add(gap())
        add(cells())
    }

    private fun mediumMinimal(): List<RemoteViews> {
        val view = RemoteViews(pkg, R.layout.wp_split_fill)
        listOf(ramadanLabel?.let { label(R.drawable.ic_w_moon, it) } ?: icon(next.kind.icon),
            spacer(), title(Title.XL, head.name), headTimeLarge())
            .forEach { view.addView(R.id.left, it) }
        val prayers = schedule.prayers
        val index = prayers.indexOfFirst { it.kind == next.kind }
        (1..2).map { prayers[(index + it) % prayers.size] }.forEach {
            view.addView(R.id.right, row(null, it.name, text.time(it.time), size = 14f, valueTone = palette.secondary))
        }
        return listOf(view)
    }

    private fun mediumCountdown() = buildList {
        add(caption(listOfNotNull(head.name, headTime, ramadanLabel).joinToString(" · ")))
        add(spacer())
        add(timer(Timer.XL, head.time))
        add(spacer())
        add(bar(schedule.progress))
    }

    private fun large() = buildList {
        val now = schedule.now
        val weekday = if (config.showHijri) "${text.weekday(now)} ${text.hijri(schedule.hijriMillis)}"
        else listOfNotNull(text.weekday(now), ramadanLabel).joinToString(" · ")
        val day = listOfNotNull(weekday, schedule.lastTenLabel).joinToString(" · ")
        add(pair(day, text.gregorianDayMonth(now), palette.secondary, palette.tertiary))
        add(gap())
        add(split(
            left = listOf(title(Title.XL, head.name), body(headTime)),
            right = if (config.showCountdown) listOf(timer(Timer.S, head.time, prefixed = true, end = true)) else emptyList(),
        ))
        add(gap())
        add(bar(schedule.progress))
        add(pair(schedule.previousName, head.name, palette.secondary, palette.secondary, top = 4))
        add(gap())
        add(rows(includeSunrise = config.showExtraTimes))
        val midnight = schedule.midnight
        val lastThird = schedule.lastThird
        if (config.showExtraTimes && midnight != null && lastThird != null) {
            add(divider())
            add(pair("${midnight.name} ${text.time(midnight.time)}",
                "${lastThird.name} ${text.time(lastThird.time)}",
                palette.secondary,
                if (schedule.isInLastThird) palette.accent else palette.secondary))
        }
        add(spacer())
    }

    // MARK: - «مخصّص»

    private enum class CustomSize { SMALL, MEDIUM, MEDIUM_COMPACT, LARGE }

    private fun customSmall(layout: ContentLayout) = buildList {
        addAll(main(layout.main, CustomSize.SMALL))
        add(spacer())
        layout.items.forEach { addAll(item(it, CustomSize.SMALL)) }
    }

    /** العنصر البارز وبجانبه الأسطر، ثم الشريط وصف الصلوات بعرض الودجت. */
    private fun customMedium(layout: ContentLayout) = buildList {
        val rows = layout.items.filterNot { it.isBlock }
        val blocks = layout.items.filter { it.isBlock }
        val compact = ContentItem.PRAYERS in blocks
        val main = main(layout.main, if (compact) CustomSize.MEDIUM_COMPACT else CustomSize.MEDIUM)
        if (rows.isEmpty()) addAll(main)
        else add(split(left = main, right = rows.flatMap { item(it, CustomSize.MEDIUM) }))
        if (blocks.isNotEmpty()) add(spacer())
        blocks.forEach { addAll(item(it, CustomSize.MEDIUM)) }
    }

    private fun customLarge(layout: ContentLayout) = buildList {
        addAll(main(layout.main, CustomSize.LARGE))
        layout.items.forEach { addAll(item(it, CustomSize.LARGE)) }
        add(spacer())
    }

    private fun main(main: MainElement, size: CustomSize): List<RemoteViews> = when (main) {
        MainElement.NEXT -> buildList {
            if (size != CustomSize.MEDIUM_COMPACT) add(headLabel())
            add(title(when (size) {
                CustomSize.MEDIUM_COMPACT -> Title.M
                CustomSize.LARGE -> Title.XL
                else -> Title.L
            }, head.name))
            add(body(headTime))
        }
        MainElement.COUNTDOWN -> listOf(
            caption(listOfNotNull("${head.name} $headTime", ramadanLabel).joinToString(" · ")),
            timer(when (size) {
                CustomSize.SMALL, CustomSize.MEDIUM_COMPACT -> Timer.L
                else -> Timer.XL
            }, head.time),
        )
        MainElement.HIJRI -> listOf(
            caption(text.weekday(schedule.now)),
            title(if (size == CustomSize.LARGE) Title.L else Title.M, text.hijri(schedule.hijriMillis)),
            body(text.gregorianDayMonth(schedule.now)),
        )
    }

    private fun item(item: ContentItem, size: CustomSize): List<RemoteViews> {
        val fontSize = when (size) {
            CustomSize.SMALL -> 13f
            CustomSize.LARGE -> 15f
            else -> 14f
        }
        fun timeRow(icon: Int, name: String, time: Long, highlighted: Boolean = false) =
            row(icon, name, text.time(time), fontSize, highlighted = highlighted)

        return when (item) {
            ContentItem.PROGRESS -> listOf(gap(), bar(schedule.progress))
            ContentItem.PRAYERS ->
                listOf(gap(), if (size == CustomSize.LARGE) rows(includeSunrise = false) else cells())
            ContentItem.COUNTDOWN -> listOf(
                row(R.drawable.ic_w_hourglass, text["widgetRemaining", "left"], null, fontSize, timerTo = head.time)
            )
            ContentItem.HIJRI -> listOf(row(R.drawable.ic_w_moon, text.hijri(schedule.hijriMillis), null, fontSize))
            ContentItem.DATE -> listOf(row(R.drawable.ic_w_calendar,
                "${text.weekday(schedule.now)} ${text.gregorianDayMonth(schedule.now)}", null, fontSize))
            ContentItem.SUNRISE -> listOf(timeRow(PrayerKind.SUNRISE.icon, schedule.sunrise.name, schedule.sunrise.time))
            ContentItem.MIDNIGHT -> schedule.midnight?.let { listOf(timeRow(R.drawable.ic_w_moon, it.name, it.time)) }.orEmpty()
            ContentItem.LAST_THIRD -> schedule.lastThird
                ?.let { listOf(timeRow(R.drawable.ic_w_moon_stars, it.name, it.time, schedule.isInLastThird)) }.orEmpty()
            ContentItem.IQAMA -> schedule.iqamaTime(content.iqamaOffsets)?.let {
                val label = content.iqamaLabel.ifEmpty { text["iqama", "Iqama"] }
                listOf(timeRow(R.drawable.ic_w_clock, "$label ${next.name}", it))
            }.orEmpty()
            ContentItem.CITY ->
                if (content.city.isEmpty()) emptyList()
                else listOf(row(R.drawable.ic_w_location, content.city, null, fontSize))
        }
    }

    // MARK: - الأجزاء

    private enum class Title(val layout: Int) { M(R.layout.wp_title_m), L(R.layout.wp_title_l), XL(R.layout.wp_title_xl) }

    private enum class Timer(val layout: Int) { S(R.layout.wp_timer_s), L(R.layout.wp_timer_l), XL(R.layout.wp_timer_xl) }

    private fun spacer() = RemoteViews(pkg, R.layout.wp_spacer)

    private fun gap() = RemoteViews(pkg, R.layout.wp_gap)

    private fun textPart(layout: Int, value: String, tone: Tone) = RemoteViews(pkg, layout).apply {
        setTextViewText(R.id.t, value)
        paint(this, R.id.t, "setTextColor", tone)
    }

    private fun title(size: Title, value: String) = textPart(size.layout, value, palette.primary)

    private fun caption(value: String, tone: Tone = palette.secondary) = textPart(R.layout.wp_caption, value, tone)

    private fun captionCenter(value: String, tone: Tone) = textPart(R.layout.wp_caption_center, value, tone)

    private fun body(value: String) = textPart(R.layout.wp_body, value, palette.secondary)

    private fun timeLarge(value: String) = textPart(R.layout.wp_time_l, value, palette.primary)

    private fun label(icon: Int, value: String) = RemoteViews(pkg, R.layout.wp_label).apply {
        setImageViewResource(R.id.i, icon)
        paint(this, R.id.i, "setColorFilter", palette.accent)
        setTextViewText(R.id.t, value)
        paint(this, R.id.t, "setTextColor", palette.secondary)
    }

    /** «القادمة» برمز الصلاة، أو «١١ رمضان» بهلال في وضع رمضان. */
    private fun headLabel() =
        ramadanLabel?.let { label(R.drawable.ic_w_moon, it) } ?: label(next.kind.icon, text["widgetNextLabel", "Next"])

    /** وقت الموعد بخط كبير؛ «حتى ٥:٤٥ ص» أطول فيصغر قليلاً كما في iOS. */
    private fun headTimeLarge() = timeLarge(headTime).apply {
        if (isSuhoor) setTextViewTextSize(R.id.t, TypedValue.COMPLEX_UNIT_SP, 20f)
    }

    private fun icon(icon: Int) = RemoteViews(pkg, R.layout.wp_icon).apply {
        setImageViewResource(R.id.i, icon)
        paint(this, R.id.i, "setColorFilter", palette.accent)
    }

    /** عدّاد تنازلي يحسبه النظام؛ لا يحتاج تحديث الودجت كل ثانية. */
    private fun timer(size: Timer, target: Long, prefixed: Boolean = false, end: Boolean = false) =
        RemoteViews(pkg, size.layout).apply { countdown(this, R.id.c, target, prefixed, palette.accent, end) }

    private fun countdown(views: RemoteViews, id: Int, target: Long, prefixed: Boolean, tone: Tone, end: Boolean = false) {
        val base = SystemClock.elapsedRealtime() + (target - System.currentTimeMillis())
        val format = if (prefixed) text["widgetInFormat", "%s"].takeIf { "%s" in it } else null
        views.setChronometer(id, base, format, true)
        views.setChronometerCountDown(id, true)
        paint(views, id, "setTextColor", tone)
        if (end) views.setInt(id, "setGravity", Gravity.END or Gravity.CENTER_VERTICAL)
    }

    private fun row(
        icon: Int?,
        label: String,
        value: String?,
        size: Float,
        highlighted: Boolean = false,
        timerTo: Long? = null,
        valueTone: Tone = palette.primary,
    ) = RemoteViews(pkg, R.layout.wp_row).apply {
        if (icon == null) setViewVisibility(R.id.i, View.GONE)
        else {
            setImageViewResource(R.id.i, icon)
            paint(this, R.id.i, "setColorFilter", palette.accent)
        }
        setTextViewText(R.id.l, label)
        setTextViewTextSize(R.id.l, TypedValue.COMPLEX_UNIT_SP, size)
        paint(this, R.id.l, "setTextColor", if (highlighted) palette.accent else palette.secondary)
        when {
            timerTo != null -> {
                setViewVisibility(R.id.v, View.GONE)
                setViewVisibility(R.id.c, View.VISIBLE)
                setTextViewTextSize(R.id.c, TypedValue.COMPLEX_UNIT_SP, size)
                countdown(this, R.id.c, timerTo, prefixed = false, tone = palette.accent)
            }
            value != null -> {
                setTextViewText(R.id.v, value)
                setTextViewTextSize(R.id.v, TypedValue.COMPLEX_UNIT_SP, size)
                paint(this, R.id.v, "setTextColor", if (highlighted) palette.accent else valueTone)
            }
            else -> setViewVisibility(R.id.v, View.GONE)
        }
    }

    private fun pair(a: String, b: String, aTone: Tone, bTone: Tone, top: Int = 0) =
        RemoteViews(pkg, R.layout.wp_pair).apply {
            setTextViewText(R.id.a, a)
            setTextViewText(R.id.b, b)
            paint(this, R.id.a, "setTextColor", aTone)
            paint(this, R.id.b, "setTextColor", bTone)
            if (top > 0 && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                setViewLayoutMargin(R.id.a, RemoteViews.MARGIN_TOP, top.toFloat(), TypedValue.COMPLEX_UNIT_DIP)
                setViewLayoutMargin(R.id.b, RemoteViews.MARGIN_TOP, top.toFloat(), TypedValue.COMPLEX_UNIT_DIP)
            }
        }

    private fun divider() = RemoteViews(pkg, R.layout.wp_divider).apply {
        fill(this, R.id.d, palette.primary, TRACK_ALPHA)
    }

    private fun split(left: List<RemoteViews>, right: List<RemoteViews>) = RemoteViews(pkg, R.layout.wp_split).apply {
        left.forEach { addView(R.id.left, it) }
        right.forEach { addView(R.id.right, it) }
        if (right.isEmpty()) setViewVisibility(R.id.right, View.GONE)
    }

    private val cellIds = listOf(
        intArrayOf(R.id.cell0_bg, R.id.cell0_name, R.id.cell0_time),
        intArrayOf(R.id.cell1_bg, R.id.cell1_name, R.id.cell1_time),
        intArrayOf(R.id.cell2_bg, R.id.cell2_name, R.id.cell2_time),
        intArrayOf(R.id.cell3_bg, R.id.cell3_name, R.id.cell3_time),
        intArrayOf(R.id.cell4_bg, R.id.cell4_name, R.id.cell4_time),
    )

    /** خانات الصلوات الخمس، والقادمة مميّزة. */
    private fun cells() = RemoteViews(pkg, R.layout.wp_cells).apply {
        schedule.prayers.forEachIndexed { i, item ->
            val (bg, name, time) = cellIds[i].let { Triple(it[0], it[1], it[2]) }
            val isNext = schedule.isNext(item)
            val passed = schedule.isPassed(item)
            setTextViewText(name, item.name)
            setTextViewText(time, text.time(item.time, period = false))
            paint(this, name, "setTextColor", when {
                passed -> palette.tertiary
                isNext -> palette.primary
                else -> palette.secondary
            })
            paint(this, time, "setTextColor", if (passed) palette.tertiary else palette.primary)
            if (isNext) {
                setViewVisibility(bg, View.VISIBLE)
                fill(this, bg, palette.accent, HIGHLIGHT_ALPHA)
            }
        }
    }

    private val rowIds = listOf(
        intArrayOf(R.id.row0, R.id.row0_bg, R.id.row0_name, R.id.row0_time),
        intArrayOf(R.id.row1, R.id.row1_bg, R.id.row1_name, R.id.row1_time),
        intArrayOf(R.id.row2, R.id.row2_bg, R.id.row2_name, R.id.row2_time),
        intArrayOf(R.id.row3, R.id.row3_bg, R.id.row3_name, R.id.row3_time),
        intArrayOf(R.id.row4, R.id.row4_bg, R.id.row4_name, R.id.row4_time),
        intArrayOf(R.id.row5, R.id.row5_bg, R.id.row5_name, R.id.row5_time),
    )

    /** صفوف أوقات اليوم، والشروق اختياري. */
    private fun rows(includeSunrise: Boolean) = RemoteViews(pkg, R.layout.wp_rows).apply {
        schedule.items.forEachIndexed { i, item ->
            val (row, bg, name, time) = rowIds[i].let { listOf(it[0], it[1], it[2], it[3]) }
            if (!item.kind.isPrayer && !includeSunrise) {
                setViewVisibility(row, View.GONE)
                return@forEachIndexed
            }
            val isNext = schedule.isNext(item)
            val tone = if (schedule.isPassed(item)) palette.tertiary else palette.primary
            val size = if (item.kind.isPrayer) 15f else 13f
            setTextViewText(name, item.name)
            setTextViewText(time, text.time(item.time))
            listOf(name, time).forEach {
                paint(this, it, "setTextColor", tone)
                setTextViewTextSize(it, TypedValue.COMPLEX_UNIT_SP, size)
            }
            if (isNext) {
                setViewVisibility(bg, View.VISIBLE)
                fill(this, bg, palette.accent, HIGHLIGHT_ALPHA)
            }
        }
    }

    private fun bar(fraction: Float) = RemoteViews(pkg, R.layout.wp_bar).apply {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            setViewVisibility(R.id.pb, View.VISIBLE)
            setProgressBar(R.id.pb, 1000, (fraction * 1000).toInt(), false)
            tint(this, R.id.pb, "setProgressTintList", palette.accent)
            tint(this, R.id.pb, "setProgressBackgroundTintList", palette.track)
        } else {
            setViewVisibility(R.id.pi, View.VISIBLE)
            setImageViewBitmap(R.id.pi, drawBar(fraction))
        }
    }

    /** «١١ رمضان» وشارة «العشر الأواخر» قبل الشريط في سطر واحد. */
    private fun barLabel(label: String, chip: String?, fraction: Float) = RemoteViews(pkg, R.layout.wp_bar_label).apply {
        setTextViewText(R.id.l, label)
        paint(this, R.id.l, "setTextColor", palette.secondary)
        if (chip != null) {
            setViewVisibility(R.id.chip, View.VISIBLE)
            setTextViewText(R.id.chip_t, chip)
            paint(this, R.id.chip_t, "setTextColor", palette.accent)
            fill(this, R.id.chip_bg, palette.accent, CHIP_ALPHA)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            setViewVisibility(R.id.pb, View.VISIBLE)
            setProgressBar(R.id.pb, 1000, (fraction * 1000).toInt(), false)
            tint(this, R.id.pb, "setProgressTintList", palette.accent)
            tint(this, R.id.pb, "setProgressBackgroundTintList", palette.track)
        } else {
            setViewVisibility(R.id.pi, View.VISIBLE)
            setImageViewBitmap(R.id.pi, drawBar(fraction))
        }
    }

    private fun ring(fraction: Float, countdownTo: Long?, centerText: String) = RemoteViews(pkg, R.layout.wp_ring).apply {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            setViewVisibility(R.id.pb, View.VISIBLE)
            setProgressBar(R.id.pb, 1000, (fraction * 1000).toInt(), false)
            tint(this, R.id.pb, "setProgressTintList", palette.accent)
            tint(this, R.id.pb, "setProgressBackgroundTintList", palette.track)
        } else {
            setViewVisibility(R.id.pi, View.VISIBLE)
            setImageViewBitmap(R.id.pi, drawRing(fraction))
        }
        if (countdownTo != null) {
            countdown(this, R.id.c, countdownTo, prefixed = false, tone = palette.primary)
        } else {
            setViewVisibility(R.id.c, View.GONE)
            setViewVisibility(R.id.t, View.VISIBLE)
            setTextViewText(R.id.t, centerText)
            paint(this, R.id.t, "setTextColor", palette.primary)
        }
    }

    // MARK: - الألوان

    /**
     * في «حسب الجهاز» يعطي المشغّلَ لوني النهار والليل فيبدّل بينهما بنفسه (أندرويد ١٢ فأحدث)؛
     * وقبله أو في المظهر الثابت يكفي لون الوضع الحالي.
     */
    private fun paint(views: RemoteViews, id: Int, method: String, tone: Tone) {
        if (palette.followsSystem && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setColorInt(id, method, tone.day, tone.night)
        } else {
            views.setInt(id, method, palette.now(tone))
        }
    }

    /**
     * لون شفاف لصورة بيضاء: setColorFilter يخلط اللون الشفاف مع الأبيض فيخرج معتماً فاتحاً،
     * فيُلوَّن باللون المعتم وتوضع الشفافية على الصورة نفسها.
     */
    private fun fill(views: RemoteViews, id: Int, tone: Tone, alpha: Float) {
        paint(views, id, "setColorFilter", tone)
        views.setInt(id, "setImageAlpha", (alpha * 255).toInt())
    }

    private fun tint(views: RemoteViews, id: Int, method: String, tone: Tone) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        views.setColorStateList(id, method, ColorStateList.valueOf(tone.day), ColorStateList.valueOf(tone.night))
    }

    // MARK: - صور ما قبل أندرويد ١٢

    private fun px(dp: Float) = (dp * context.resources.displayMetrics.density).toInt().coerceAtLeast(1)

    private fun drawBar(fraction: Float): Bitmap {
        val width = px(contentWidthDp.toFloat())
        val height = px(4f)
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        val radius = height / 2f
        paint.color = palette.now(palette.track)
        canvas.drawRoundRect(RectF(0f, 0f, width.toFloat(), height.toFloat()), radius, radius, paint)
        val fill = width * fraction
        if (fill > 0) {
            paint.color = palette.now(palette.accent)
            val rect = if (text.isRtl) RectF(width - fill, 0f, width.toFloat(), height.toFloat())
            else RectF(0f, 0f, fill, height.toFloat())
            canvas.drawRoundRect(rect, radius, radius, paint)
        }
        return bitmap
    }

    private fun drawRing(fraction: Float): Bitmap {
        val size = px(78f)
        val stroke = px(6f).toFloat()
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
}
