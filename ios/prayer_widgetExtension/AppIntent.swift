//
//  AppIntent.swift
//  prayer_widgetExtension
//
//  Created by Hawazen Mahmood on 11/15/25.
//

import WidgetKit
import AppIntents

/// نمط عرض الودجت؛ يُختار من «تعديل الأداة» لكل نسخة على حدة.
@available(iOS 17.0, *)
enum PrayerWidgetStyle: String, AppEnum {
    case standard
    case fajr
    case minimal
    case countdown
    /// العناصر التي اختارها المستخدم لهذا المقاس من صفحة «تخصيص الودجات» في التطبيق.
    case custom

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "نمط العرض" }

    static var caseDisplayRepresentations: [PrayerWidgetStyle: DisplayRepresentation] {
        [
            .standard: "قياسي",
            .fajr: "الفجر",
            .minimal: "مبسّط",
            .countdown: "عدّاد كبير",
            .custom: "مخصّص",
        ]
    }
}

@available(iOS 17.0, *)
struct ConfigurationAppIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "أوقات الصلاة" }
    static var description: IntentDescription { "اختر ما تعرضه الأداة." }

    @Parameter(title: "نمط العرض", default: .standard)
    var style: PrayerWidgetStyle

    @Parameter(title: "العدّ التنازلي", default: true)
    var showCountdown: Bool

    @Parameter(title: "التاريخ الهجري", default: true)
    var showHijri: Bool

    @Parameter(title: "الشروق وأوقات الليل", default: true)
    var showExtraTimes: Bool

    /// يتبدّل وحده في رمضان: الإفطار نهاراً والسحور ليلاً. يُطفأ لهذه النسخة وحدها.
    @Parameter(title: "نمط رمضان", default: true)
    var ramadanMode: Bool

    init() {}

    init(style: PrayerWidgetStyle, showCountdown: Bool = true, showHijri: Bool = true, showExtraTimes: Bool = true) {
        self.style = style
        self.showCountdown = showCountdown
        self.showHijri = showHijri
        self.showExtraTimes = showExtraTimes
    }
}
