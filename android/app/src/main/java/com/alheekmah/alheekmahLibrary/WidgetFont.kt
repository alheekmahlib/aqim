package com.alheekmah.alheekmahLibrary

import android.content.Context
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Rect
import android.os.Build
import android.text.Layout
import android.util.TypedValue
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.Chronometer
import android.widget.FrameLayout
import android.widget.RemoteViews
import android.widget.TextView
import androidx.core.widget.TextViewCompat
import com.alheekmah.aqimApp.R
import java.util.concurrent.ConcurrentHashMap
import kotlin.math.ceil

/**
 * حجم خط الودجات بمقياس واحد (مفتاح `widgetFontScale`، عقد مع WidgetFontScale في
 * WidgetFont.swift وwidget_appearance_service.dart). الأحجام الأساسية تُقرأ من التخطيطات
 * نفسها فلا تتكرر هنا.
 */
class WidgetFont(
    private val context: Context,
    private val scale: Float = 1f,
    /** تبقى العناوين والعدّادات على autoSize فتنكمش لتتسع، بدل حجم محدد قد يُقَصّ (وكذلك قبل أندرويد ١٢). */
    private val autoTitles: Boolean = false,
) {

    /** جزء من تخطيط، وكل نصوصه بالمقياس، وصفوفه الثابتة الارتفاع بنصف التكبير (فيها فسحة). */
    fun part(layout: Int): RemoteViews {
        if (scale == 1f) return RemoteViews(context.packageName, layout)
        val base = metrics(context, layout)
        if (base.title != null && !autoTitles && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val scaled = if (base.title.timer) R.layout.wp_timer_scaled else R.layout.wp_title_scaled
            return RemoteViews(context.packageName, scaled).also {
                size(it, base.title.id, base.title.sp)
                it.setViewLayoutHeight(base.title.id, base.title.dp * scale, TypedValue.COMPLEX_UNIT_DIP)
            }
        }
        return RemoteViews(context.packageName, layout).apply {
            for ((id, sp) in base.texts) size(this, id, sp)
            if (scale > 1f && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val factor = 1 + (scale - 1) * ROW_SHARE
                for ((id, dp) in base.heights) setViewLayoutHeight(id, dp * factor, TypedValue.COMPLEX_UNIT_DIP)
            }
        }
    }

    fun size(views: RemoteViews, id: Int, sp: Float) =
        views.setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_SP, sp * scale)

    /** تخطيط هو عنوان أو عدّاد يضبط حجمه بنفسه: حجمه الأقصى وارتفاعه. */
    private class Title(val id: Int, val sp: Float, val dp: Float, val timer: Boolean)

    private class Metrics(val title: Title?, val texts: Map<Int, Float>, val heights: Map<Int, Float>)

    companion object {
        private const val KEY = "widgetFontScale"
        private const val MIN = 0.8f
        private const val MAX = 1.4f
        private const val STEP = 0.05f
        private const val ROW_SHARE = 0.5f

        private val cache = ConcurrentHashMap<Int, Metrics>()

        private fun requested(prefs: SharedPreferences): Float =
            prefs.getString(KEY, null)?.toFloatOrNull()?.takeIf { it.isFinite() }?.coerceIn(MIN, MAX) ?: 1f

        /**
         * يرسم الودجت بالحجم المطلوب، أو بأكبر حجم دونه لا يُقَصّ معه نص. القياس على أبعاد
         * الودجت الفعلية، فالحدّ يتبع عدد العناصر ولغتها وحجم خط الجهاز. وما كان مقصوصاً في
         * الحجم الافتراضي لا يُحتسب على التكبير.
         */
        fun fit(
            context: Context,
            prefs: SharedPreferences,
            size: ResolvedSize,
            render: (WidgetFont) -> RemoteViews,
        ): RemoteViews {
            val requested = requested(prefs)
            if (requested == 1f) return render(WidgetFont(context))
            if (requested < 1f) {
                val views = render(WidgetFont(context, requested))
                return if (clippedTexts(context, views, size) == 0) views
                else render(WidgetFont(context, requested, autoTitles = true))
            }
            val normal = render(WidgetFont(context))
            val allowed = clippedTexts(context, normal, size) ?: return normal
            var scale = requested
            while (scale > 1f + STEP / 2) {
                val views = render(WidgetFont(context, scale))
                val clipped = clippedTexts(context, views, size)
                if (clipped != null && clipped <= allowed) return views
                scale -= STEP
            }
            return normal
        }

        /**
         * عدد النصوص المقصوصة عرضاً أو ارتفاعاً، أو null إن زاد المحتوى على ارتفاع الودجت
         * (فيُدفع آخره، نصاً كان أو شريطاً أو زراً، خارجها) أو تعذّر القياس.
         */
        private fun clippedTexts(context: Context, views: RemoteViews, size: ResolvedSize): Int? = try {
            val density = context.resources.displayMetrics.density
            val width = (size.widthDp * density).toInt()
            val height = (size.heightDp * density).toInt()
            val root = views.apply(context, FrameLayout(context))
            val content = root.findViewById<View>(R.id.widget_content)
            content.measure(
                View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
            )
            if (content.measuredHeight > height) return null
            root.measure(
                View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY),
            )
            root.layout(0, 0, width, height)
            countClipped(root, root, slack = density.toInt().coerceAtLeast(1))
        } catch (_: Exception) {
            null
        }

        private fun countClipped(root: View, view: View, slack: Int): Int = when {
            view.visibility != View.VISIBLE -> 0
            view is TextView -> if (view.text.isNotEmpty() && isClipped(root, view, slack)) 1 else 0
            view is ViewGroup -> (0 until view.childCount).sumOf { countClipped(root, view.getChildAt(it), slack) }
            else -> 0
        }

        private fun isClipped(root: View, view: TextView, slack: Int): Boolean {
            val layout = view.layout ?: return true
            val width = view.width - view.compoundPaddingLeft - view.compoundPaddingRight
            if (view.maxLines == 1) {
                if (ceil(Layout.getDesiredWidth(view.text, view.paint)) > width + slack) return true
            } else if (layout.lineCount > view.maxLines || layout.getEllipsisCount(layout.lineCount - 1) > 0) {
                return true
            }
            val lines = layout.lineCount.coerceAtMost(view.maxLines)
            // السطر بلا حشوة الخط: من أعلى الحروف إلى أسفلها.
            val textHeight = layout.getLineDescent(lines - 1) + layout.getLineBaseline(lines - 1) -
                (layout.getLineBaseline(0) + layout.getLineAscent(0))
            if (textHeight > view.height + slack) return true
            // لا يخرج النص عن أيّ حاوية فوقه حتى جذر الودجت.
            val rect = Rect(0, 0, view.width, view.height)
            var child: View = view
            while (child !== root) {
                val parent = child.parent as? ViewGroup ?: break
                rect.offset(child.left, child.top)
                if (rect.top < parent.paddingTop - slack ||
                    rect.bottom > parent.height - parent.paddingBottom + slack) return true
                child = parent
            }
            return false
        }

        /** أحجام نصوص التخطيط (sp) وارتفاعات حاوياتها الثابتة (dp)، بمقياس خط ١. */
        private fun metrics(context: Context, layout: Int): Metrics = cache.getOrPut(layout) {
            val plain = context.createConfigurationContext(
                Configuration(context.resources.configuration).apply { fontScale = 1f }
            )
            val density = plain.resources.displayMetrics.density
            val texts = mutableMapOf<Int, Float>()
            val heights = mutableMapOf<Int, Float>()

            /** هل في الشجرة نص يكبر؟ ما يضبط حجمه بنفسه (autoSize) يبقى كما هو. */
            fun visit(view: View): Boolean {
                if (view is TextView) {
                    val auto = TextViewCompat.getAutoSizeTextType(view) != TextViewCompat.AUTO_SIZE_TEXT_TYPE_NONE
                    if (auto || view.id == View.NO_ID) return false
                    texts[view.id] = view.textSize / density
                    return true
                }
                if (view !is ViewGroup) return false
                var scales = false
                for (i in 0 until view.childCount) if (visit(view.getChildAt(i))) scales = true
                val height = view.layoutParams?.height ?: 0
                if (scales && height > 0 && view.id != View.NO_ID) heights[view.id] = height / density
                return scales
            }
            val root = LayoutInflater.from(plain).inflate(layout, FrameLayout(plain), false)
            visit(root)
            val title = (root as? TextView)
                ?.takeIf { TextViewCompat.getAutoSizeMaxTextSize(it) > 0 }
                ?.let {
                    Title(it.id, TextViewCompat.getAutoSizeMaxTextSize(it) / density,
                        it.layoutParams.height / density, it is Chronometer)
                }
            Metrics(title, texts, heights)
        }
    }
}
