package com.alheekmah.aqimApp

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.provider.Settings
import android.widget.RemoteViews
import java.util.Locale
import org.json.JSONArray
import org.json.JSONObject

/// بيانات عرض إشعار العدّ التنازلي — نفس حقول بطاقة iOS حرفيًا.
/// النصوص مترجمة سلفًا من Dart؛ هنا تُعرض كما هي.
data class PrayerCountdownData(
    val nextLabel: String,
    val nextName: String,
    val nextTime: String,
    val nextAtMillis: Long,
    val elapsedLabel: String,
    val prevName: String,
    val prevAtMillis: Long,
    /** وقت أذان السابقة نصًا (فارغ إن لم تكن). */
    val prevTime: String = "",
    /** إقامة السابقة إن كانت صلاةً لها إقامة، وإلا 0. */
    val iqamaAtMillis: Long = 0L,
    val iqamaTime: String = "",
    val iqamaLabel: String = "",
    /** خانتا القادمة والسابقة (0 الفجر … 7 الثلث الأخير)، أو -1. */
    val nextIndex: Int = -1,
    val prevIndex: Int = -1
) {
    /** بين أذان السابقة وإقامتها: الكبسولة تعرض المنقضي منذ الأذان. */
    fun inIqamaWindow(now: Long): Boolean =
        iqamaAtMillis > 0L && now >= prevAtMillis && now < iqamaAtMillis

    fun toJson(): JSONObject = JSONObject()
        .put("nextLabel", nextLabel)
        .put("nextName", nextName)
        .put("nextTime", nextTime)
        .put("nextAt", nextAtMillis)
        .put("elapsedLabel", elapsedLabel)
        .put("prevName", prevName)
        .put("prevAt", prevAtMillis)
        .put("prevTime", prevTime)
        .put("iqamaAt", iqamaAtMillis)
        .put("iqamaTime", iqamaTime)
        .put("iqamaLabel", iqamaLabel)
        .put("nextIndex", nextIndex)
        .put("prevIndex", prevIndex)

    companion object {
        fun fromJson(o: JSONObject): PrayerCountdownData = PrayerCountdownData(
            nextLabel = o.optString("nextLabel"),
            nextName = o.optString("nextName"),
            nextTime = o.optString("nextTime"),
            nextAtMillis = o.optLong("nextAt", System.currentTimeMillis()),
            elapsedLabel = o.optString("elapsedLabel"),
            prevName = o.optString("prevName"),
            prevAtMillis = o.optLong("prevAt", System.currentTimeMillis()),
            prevTime = o.optString("prevTime"),
            iqamaAtMillis = o.optLong("iqamaAt", 0L),
            iqamaTime = o.optString("iqamaTime"),
            iqamaLabel = o.optString("iqamaLabel"),
            nextIndex = o.optInt("nextIndex", -1),
            prevIndex = o.optInt("prevIndex", -1)
        )
    }
}

/** وحدتا الوقت وأرقام اللغة لنص الكبسولة القصير؛ مترجمة سلفًا من Dart. */
data class CapsuleUnits(val hour: String, val minute: String, val zeroDigit: Char)

/**
 * يدير إشعار العدّ الدائم للصلاة القادمة على مستوى أندرويد الأصلي.
 *
 * الإشعار بتخطيط مخصص (RemoteViews) بعدّادَي Chronometer أصليين يحدّثهما
 * النظام كل ثانية — تنازلي حتى الصلاة القادمة وتصاعدي منذ السابقة —
 * كبطاقة Live Activity في iOS تمامًا: صفر بطارية، ويعمل بعد قتل التطبيق
 * وفي وضع Doze بلا أي خدمة أمامية. كل ما نفعله هنا هو إعادة النشر
 * بحقول جديدة لحظة كل حدّ صلاة (نصوص جاهزة تمرَّر من Dart وتُخزَّن)،
 * وتسليح منبّه الحدّ التالي.
 */
object PrayerCountdownNotifier {

    /// نفس قناة flutter السابقة (أهمية منخفضة؛ بلا صوت).
    const val CHANNEL_ID = "prayer_countdown"
    const val NOTIFICATION_ID = 19000

    const val ACTION_BOUNDARY = "com.alheekmah.aqimApp.PRAYER_COUNTDOWN_BOUNDARY"
    const val ACTION_REFRESH = "com.alheekmah.aqimApp.PRAYER_COUNTDOWN_REFRESH"
    const val ACTION_TICK = "com.alheekmah.aqimApp.PRAYER_COUNTDOWN_TICK"
    const val EXTRA_INDEX = "index"

    /// معرّف ثابت للمنبّه المسلّح الوحيد في أي لحظة.
    private const val ALARM_REQUEST_CODE = 4242
    private const val TICK_REQUEST_CODE = 4244

    private const val PREFS = "prayer_countdown"
    private const val KEY_ENABLED = "enabled"
    private const val KEY_CURRENT = "current"
    private const val KEY_ENTRIES = "entries"
    private const val KEY_REFRESH_LABEL = "refresh_label"
    private const val KEY_CAPSULE = "capsule"
    private const val KEY_HOUR = "capsule_hour"
    private const val KEY_MINUTE = "capsule_minute"
    private const val KEY_ZERO = "capsule_zero"

    private const val MINUTE_MILLIS = 60_000L

    /** أطول اسم يبقى الوقت بعده ظاهرًا إن قصّت الجزيرة آخر النص. */
    private const val MAX_LEADING_NAME = 9

    /**
     * شركات ترسم الإشعار المباشر في جزيرتها وتتجاهل عدّاده: تعرض
     * shortCriticalText، وإلا العنوان (HyperOS وColorOS/OxygenOS) أو اسم
     * التطبيق (OriginOS). أندرويد الخام وMagicOS يحرّكان العدّاد بنفسيهما.
     */
    private val STATIC_ISLAND_VENDORS =
        setOf("xiaomi", "redmi", "poco", "oppo", "oneplus", "realme", "vivo", "iqoo")

    /** Notification.EXTRA_REQUEST_PROMOTED_ONGOING (أندرويد 16)؛ نصًا لأن
     *  الثابت لا يظهر في كل نسخ SDK. */
    private const val EXTRA_REQUEST_PROMOTED = "android.requestPromotedOngoing"

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // ─── واجهة القناة (تُستدعى من MainActivity) ───

    /** يستقبل الحالة الراهنة والحدود الجاهزة من Dart: يخزّنها، ينشر
     *  الراهنة، ويسلّح الحدّ القادم. */
    fun syncBoundaries(
        context: Context,
        current: Map<String, Any?>,
        entries: List<Map<String, Any?>>,
        refreshLabel: String,
        capsule: Boolean = false,
        units: CapsuleUnits = CapsuleUnits("h", "min", '0')
    ) {
        val currentJson = mapToJson(current)
        val entriesJson = JSONArray()
        for (entry in entries) {
            entriesJson.put(mapToJson(entry))
        }
        prefs(context).edit()
            .putBoolean(KEY_ENABLED, true)
            .putString(KEY_CURRENT, currentJson.toString())
            .putString(KEY_ENTRIES, entriesJson.toString())
            .putString(KEY_REFRESH_LABEL, refreshLabel)
            .putBoolean(KEY_CAPSULE, capsule)
            .putString(KEY_HOUR, units.hour)
            .putString(KEY_MINUTE, units.minute)
            .putString(KEY_ZERO, units.zeroDigit.toString())
            .apply()

        post(context, PrayerCountdownData.fromJson(currentJson))
        armNext(context)
    }

    /** إلغاء كامل: إخفاء الإشعار وإطفاء المنبّه ومسح الحالة. */
    fun cancel(context: Context) {
        prefs(context).edit().clear().apply()
        alarmManager(context).cancel(boundaryPendingIntent(context))
        alarmManager(context).cancel(tickPendingIntent(context))
        notificationManager(context).cancel(NOTIFICATION_ID)
    }

    /** استلام حدّ صلاة: انشر بيانات الحدّ ثم سلّح التالي. */
    fun onBoundary(context: Context, index: Int) {
        val entries = readEntries(context) ?: return
        if (entries.optJSONObject(index) == null) return
        // A delayed alarm must show the latest elapsed boundary, not its old index.
        onSystemEvent(context)
    }

    /** حدث نظام (إقلاع/وقت/منطقة/تاريخ/لغة): إعادة نشر وتسليح إن كانت
     *  الميزة مفعلة. الأوقات المخزونة قد تتقادم بعد تغيير المنطقة
     *  الزمنية؛ يصحّحها أول تشغيل قادم لـ Dart. */
    fun onSystemEvent(context: Context) {
        if (!prefs(context).getBoolean(KEY_ENABLED, false)) return
        val data = resolveCurrentData(context) ?: return
        post(context, data)
        armNext(context)
    }

    /** دقيقة جديدة: أعد النشر بالنص القصير المحدَّث (post يسلّح التالية). */
    fun onTick(context: Context) {
        if (!prefs(context).getBoolean(KEY_ENABLED, false)) return
        post(context, resolveCurrentData(context) ?: return)
    }

    // ─── الكبسولة (Live Updates) ───

    /** كبسولة شريط الحالة متاحة من أندرويد 16. */
    fun capsuleSupported(): Boolean = Build.VERSION.SDK_INT >= 36

    /** هل يسمح المستخدم للتطبيق بالإشعارات المروَّجة (الكبسولة)؟ */
    fun canPostCapsule(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < 36) return false
        return notificationManager(context).canPostPromotedNotifications()
    }

    /** صفحة النظام التي يفعّل منها المستخدم «الإشعارات المباشرة» للتطبيق. */
    fun openCapsuleSettings(context: Context) {
        if (Build.VERSION.SDK_INT < 36) return
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_PROMOTION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        runCatching { context.startActivity(intent) }.onFailure {
            context.startActivity(
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        }
    }

    private fun capsuleMode(context: Context): Boolean =
        prefs(context).getBoolean(KEY_CAPSULE, false) && canPostCapsule(context)

    /** جزيرة لا تحرّك العدّاد: نكتب لها الوقت نصًا ونحدّثه كل دقيقة. */
    private fun needsStaticText(): Boolean =
        Build.MANUFACTURER.lowercase(Locale.ROOT) in STATIC_ISLAND_VENDORS

    private fun canTick(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarmManager(context).canScheduleExactAlarms()

    private fun capsuleUnits(context: Context): CapsuleUnits = prefs(context).let {
        CapsuleUnits(
            hour = it.getString(KEY_HOUR, null) ?: "h",
            minute = it.getString(KEY_MINUTE, null) ?: "min",
            zeroDigit = it.getString(KEY_ZERO, null)?.firstOrNull() ?: '0'
        )
    }

    /**
     * «المغرب +12 د» منذ الأذان حتى الإقامة، ثم «العشاء 47 د» أو «العصر 1س 5د».
     * بلا إذن المنبّه الدقيق قد يتأخر التحديث، فيُكتب وقت ثابت لا يتقادم:
     * «الإقامة ٤:٣٨ م» أو «العشاء ٥:٥٠ م».
     */
    private fun capsuleText(context: Context, data: PrayerCountdownData, now: Long): String {
        val waitingIqama = data.inIqamaWindow(now)
        if (!canTick(context)) {
            return if (waitingIqama) "${data.iqamaLabel} ${data.iqamaTime}" else "${data.nextName} ${data.nextTime}"
        }
        val units = capsuleUnits(context)
        fun digits(value: Long) = value.toString().map { units.zeroDigit + (it - '0') }.joinToString("")
        val name: String
        val time: String
        if (waitingIqama) {
            name = data.prevName
            // عزل الاتجاه يبقي علامة + قبل الرقم في النص العربي.
            time = "\u2066+${digits((now - data.prevAtMillis) / MINUTE_MILLIS)}\u2069 ${units.minute}"
        } else {
            name = data.nextName
            val left = ((data.nextAtMillis - now).coerceAtLeast(0L) + MINUTE_MILLIS - 1) / MINUTE_MILLIS
            time = if (left < 60) "${digits(left)} ${units.minute}"
            else "${digits(left / 60)}${units.hour} ${digits(left % 60)}${units.minute}"
        }
        return if (name.length <= MAX_LEADING_NAME) "$name $time" else "$time $name"
    }

    /** رمز الخانة مكان شعار التطبيق في الكبسولة، كرموز الودجات. */
    private fun slotIcon(index: Int): Int = when (index) {
        0 -> R.drawable.ic_w_fajr
        1 -> R.drawable.ic_w_sunrise
        2 -> R.drawable.ic_w_sun
        3 -> R.drawable.ic_w_sun_low
        4 -> R.drawable.ic_w_sunset
        5, 7 -> R.drawable.ic_w_moon_stars
        6 -> R.drawable.ic_w_moon
        else -> R.drawable.ic_notification
    }

    // ─── النشر ───

    private fun notificationManager(context: Context): NotificationManager =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun alarmManager(context: Context): AlarmManager =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun ensureChannel(context: Context) {
        val manager = notificationManager(context)
        if (manager.getNotificationChannel(CHANNEL_ID) == null) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "العد التنازلي للصلاة",
                    NotificationManager.IMPORTANCE_LOW
                ).apply { setSound(null, null) }
            )
        }
    }

    /// يبني تخطيط العدّادين ويثبّت أساسيهما على خط elapsedRealtime.
    ///  [compact]: تخطيط السطرين للعرض المطويّ (ارتفاعه ~48dp فقط)، وإلا
    ///  التخطيط الكامل بوسومه للعرض الموسَّع.
    private fun buildViews(context: Context, data: PrayerCountdownData, compact: Boolean): RemoteViews {
        val views = if (compact) {
            RemoteViews(context.packageName, R.layout.notification_prayer_countdown_small).apply {
                setTextViewText(R.id.prayer_countdown_next_name, "${data.nextName} ${data.nextTime}")
                setTextViewText(R.id.prayer_countdown_prev_name, "${data.elapsedLabel} ${data.prevName}")
            }
        } else {
            RemoteViews(context.packageName, R.layout.notification_prayer_countdown).apply {
                setTextViewText(R.id.prayer_countdown_next_label, data.nextLabel)
                setTextViewText(R.id.prayer_countdown_next_name, "${data.nextName} ${data.nextTime}")
                setTextViewText(R.id.prayer_countdown_elapsed_label, data.elapsedLabel)
                setTextViewText(R.id.prayer_countdown_prev_name, data.prevName)
                val now = System.currentTimeMillis()
                if (data.iqamaAtMillis > now && data.iqamaTime.isNotEmpty()) {
                    setTextViewText(R.id.prayer_countdown_iqama, "${data.iqamaLabel} ${data.iqamaTime}")
                    setViewVisibility(R.id.prayer_countdown_iqama, android.view.View.VISIBLE)
                } else {
                    setViewVisibility(R.id.prayer_countdown_iqama, android.view.View.GONE)
                }
            }
        }

        val nowWall = System.currentTimeMillis()
        val nowElapsed = SystemClock.elapsedRealtime()
        // تنازلي: يعرض المتبقي حتى nextAt (سمة countDown في التخطيط).
        views.setChronometer(
            R.id.prayer_countdown_next_chrono,
            nowElapsed + (data.nextAtMillis - nowWall),
            null,
            true
        )
        // تصاعدي: يعرض المنقضي منذ prevAt.
        views.setChronometer(
            R.id.prayer_countdown_elapsed_chrono,
            nowElapsed - (nowWall - data.prevAtMillis),
            null,
            true
        )
        return views
    }

    private fun buildNotification(context: Context, data: PrayerCountdownData): Notification {
        val openAppIntent = PendingIntent.getActivity(
            context,
            0,
            context.packageManager.getLaunchIntentForPackage(context.packageName),
            PendingIntent.FLAG_IMMUTABLE
        )
        // العنوان/النص القياسيان احتياط وصولية (قارئات الشاشة) فقط؛
        // العرض الفعلي هو التخطيط المخصص أعلاه.
        val refreshIntent = PendingIntent.getBroadcast(
            context, 4243,
            Intent(context, CountdownNotificationReceiver::class.java).setAction(ACTION_REFRESH),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val builder = Notification.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentIntent(openAppIntent)
            .addAction(Notification.Action.Builder(
                null, prefs(context).getString(KEY_REFRESH_LABEL, "Refresh"), refreshIntent
            ).build())
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_STOPWATCH)
        if (capsuleMode(context)) {
            applyCapsule(context, builder, data)
        } else {
            builder
                .setContentTitle("${data.nextLabel}: ${data.nextName} ${data.nextTime}")
                .setContentText("${data.elapsedLabel} ${data.prevName}")
                .setCustomContentView(buildViews(context, data, compact = true))
                .setCustomBigContentView(buildViews(context, data, compact = false))
                .setStyle(Notification.DecoratedCustomViewStyle())
        }
        return builder.build()
    }

    /**
     * قالب النظام القياسي مع طلب الترويج (Live Update): النظام يرفض الترويج
     * مع أي RemoteViews، ويعرض عدّاد الإشعار في كبسولة شريط الحالة.
     *
     * بين الأذان والإقامة: الصلاة الحالية ووقتها، وعدّاد تصاعدي منذ الأذان،
     * ووقت الإقامة. وبعد الإقامة: عدّ تنازلي للقادمة. منبّه الحدّ يعيد النشر
     * لحظة الإقامة فيتبدّل الطوران. والتوسيع يعرض السابقة وإقامتها والقادمة معًا.
     */
    private fun applyCapsule(context: Context, builder: Notification.Builder, data: PrayerCountdownData) {
        val now = System.currentTimeMillis()
        val waitingIqama = data.inIqamaWindow(now)
        // «الظهر ١٢:٠٧ م · الإقامة ١٢:٢٢ م»
        val prevLine = listOf(
            "${data.prevName} ${data.prevTime}".takeIf { data.prevTime.isNotEmpty() },
            "${data.iqamaLabel} ${data.iqamaTime}".takeIf { data.iqamaTime.isNotEmpty() }
        ).filterNotNull().joinToString(" · ")
        if (waitingIqama) {
            // «مضى على الظهر • 12:30» ثم سطر السابقة وإقامتها.
            builder
                .setContentTitle("${data.elapsedLabel} ${data.prevName}")
                .setContentText(prevLine)
                .setStyle(Notification.BigTextStyle().bigText(
                    "$prevLine\n${data.nextLabel}: ${data.nextName} ${data.nextTime}"
                ))
                .setWhen(data.prevAtMillis)
                .setUsesChronometer(true)
                .setChronometerCountDown(false)
        } else {
            // «العصر ٢:٣٦ م • 1:05:07» ثم «الصلاة القادمة».
            builder
                .setContentTitle("${data.nextName} ${data.nextTime}")
                .setContentText(data.nextLabel)
                .setStyle(Notification.BigTextStyle().bigText(
                    listOf(data.nextLabel, prevLine).filter { it.isNotEmpty() }.joinToString("\n")
                ))
                .setWhen(data.nextAtMillis)
                .setUsesChronometer(true)
                .setChronometerCountDown(true)
        }
        if (Build.VERSION.SDK_INT >= 36 && needsStaticText()) {
            builder.setShortCriticalText(capsuleText(context, data, now))
        }
        builder
            .setSmallIcon(slotIcon(if (waitingIqama) data.prevIndex else data.nextIndex))
            .setShowWhen(true)
            .addExtras(Bundle().apply { putBoolean(EXTRA_REQUEST_PROMOTED, true) })
    }

    private fun post(context: Context, data: PrayerCountdownData) {
        ensureChannel(context)
        try {
            notificationManager(context).notify(
                NOTIFICATION_ID,
                buildNotification(context, data)
            )
        } catch (e: SecurityException) {
            // سُحب إذن الإشعارات (أندرويد 13+)؛ لا شيء لنفعله هنا.
        }
        armTick(context, data)
    }

    /// الحالة الراهنة للعرض بعد حدث نظام: المخزونة إن ظلت صالحة، وإلا
    ///  آخر حدّ مضى من المخزون (وإلا أول حدّ قادم).
    private fun resolveCurrentData(context: Context): PrayerCountdownData? {
        val now = System.currentTimeMillis()
        prefs(context).getString(KEY_CURRENT, null)?.let {
            runCatching { PrayerCountdownData.fromJson(JSONObject(it)) }
                .getOrNull()
                ?.takeIf { it.nextAtMillis > now }
                ?.let { return it }
        }
        val entries = readEntries(context) ?: return null
        var passed: JSONObject? = null
        for (i in 0 until entries.length()) {
            val entry = entries.optJSONObject(i) ?: continue
            if (entry.optLong("at", Long.MAX_VALUE) > now) break
            passed = entry
        }
        return passed?.let { PrayerCountdownData.fromJson(it) }
            ?: entries.optJSONObject(0)?.let { PrayerCountdownData.fromJson(it) }
    }

    // ─── التسليح ───

    private fun tickPendingIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context,
        TICK_REQUEST_CODE,
        Intent(context, CountdownNotificationReceiver::class.java).setAction(ACTION_TICK),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
    )

    /**
     * يسلّح تبدّل الدقيقة التالي لنص الكبسولة. RTC بلا إيقاظ: لا يعمل
     * والشاشة نائمة، ويُنفَّذ المؤجَّل فور استيقاظها؛ فلا يستهلك البطارية.
     */
    private fun armTick(context: Context, data: PrayerCountdownData) {
        val manager = alarmManager(context)
        val pending = tickPendingIntent(context)
        val now = System.currentTimeMillis()
        if (!needsStaticText() || !capsuleMode(context) || !canTick(context) || data.nextAtMillis <= now) {
            manager.cancel(pending)
            return
        }
        val untilFlip = if (data.inIqamaWindow(now)) {
            MINUTE_MILLIS - (now - data.prevAtMillis) % MINUTE_MILLIS
        } else {
            ((data.nextAtMillis - now) % MINUTE_MILLIS).let { if (it == 0L) MINUTE_MILLIS else it }
        }
        try {
            manager.setExact(AlarmManager.RTC, now + untilFlip + 50, pending)
        } catch (e: SecurityException) {
            manager.cancel(pending)
        }
    }

    private fun boundaryPendingIntent(context: Context): PendingIntent =
        boundaryPendingIntentWithIndex(context, 0)

    private fun boundaryPendingIntentWithIndex(
        context: Context,
        index: Int
    ): PendingIntent {
        val intent = Intent(context, CountdownNotificationReceiver::class.java)
            .setAction(ACTION_BOUNDARY)
            .putExtra(EXTRA_INDEX, index)
        return PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }

    /** يسحب فهرس أول حدّ مستقبلي من المخزون (بمفتاح at)، أو -1. */
    private fun nextFutureIndex(context: Context): Int {
        val entries = readEntries(context) ?: return -1
        val now = System.currentTimeMillis()
        for (i in 0 until entries.length()) {
            val entry = entries.optJSONObject(i) ?: continue
            if (entry.optLong("at", Long.MAX_VALUE) > now) return i
        }
        return -1
    }

    /** سلّح منبّه الحدّ القادم (دقيق مع التراجع المرن كنمط الأذان). */
    private fun armNext(context: Context) {
        val index = nextFutureIndex(context)
        if (index < 0) return
        val entries = readEntries(context) ?: return
        val triggerAt = entries.optJSONObject(index)?.optLong("at", 0L) ?: return

        val manager = alarmManager(context)
        val pending = boundaryPendingIntentWithIndex(context, index)
        val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            manager.canScheduleExactAlarms()
        try {
            if (canExact) {
                manager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    pending
                )
            } else {
                manager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    pending
                )
            }
        } catch (e: SecurityException) {
            manager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAt,
                pending
            )
        }
    }

    private fun readEntries(context: Context): JSONArray? {
        val raw = prefs(context).getString(KEY_ENTRIES, null) ?: return null
        return try {
            JSONArray(raw)
        } catch (e: Exception) {
            null
        }
    }

    private fun mapToJson(map: Map<String, Any?>): JSONObject {
        val json = JSONObject()
        for ((key, value) in map) {
            when (value) {
                is Boolean -> json.put(key, value)
                is Int -> json.put(key, value)
                is Long -> json.put(key, value)
                is Double -> json.put(key, value)
                else -> json.put(key, value?.toString() ?: JSONObject.NULL)
            }
        }
        return json
    }
}
