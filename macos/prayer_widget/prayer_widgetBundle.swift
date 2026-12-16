//
//  prayer_widgetBundle.swift
//  prayer_widget
//
//  ودجات أقم في macOS. ملفاتها مشتركة مع iOS (ios/prayer_widgetExtension)،
//  عدا Live Activity، فلا حاجة لنسخ أي تعديل هنا.
//

import WidgetKit
import SwiftUI

@main
struct prayer_widgetBundle: WidgetBundle {
    var body: some Widget {
        prayer_widget()
        prayer_widget_small_fajr()
        HijriWidget()
        PrayerLogWidget()
    }
}

/// ودجت الفجر الصغيرة القديمة في macOS. صارت نمط «الفجر» داخل prayerWidget كما في iOS،
/// ويبقى نوعها لأن حذفه يُزيل نسخها من أسطح مكاتب المستخدمين.
struct prayer_widget_small_fajr: Widget {
    // لا تُغيّر هذه القيمة: تغييرها يحذف الودجت من شاشات المستخدمين.
    let kind: String = "prayerWidgetSmallFajr"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FajrStyleProvider()) { entry in
            prayer_widgetExtensionEntryView(entry: entry)
        }
        .configurationDisplayName("أوقات الصلاة (الفجر)")
        .description("ودجت صغيرة بتصميم مخصّص للفجر.")
        .supportedFamilies([.systemSmall])
    }
}

/// مزوّد ودجت الصلاة بنمط «الفجر» ثابتاً.
private struct FajrStyleProvider: TimelineProvider {
    private let base = Provider()
    private var configuration: ConfigurationAppIntent { ConfigurationAppIntent(style: .fajr) }

    func placeholder(in context: Context) -> PrayerWidgetEntry {
        base.createEntry(configuration: configuration)
    }

    func getSnapshot(in context: Context, completion: @escaping (PrayerWidgetEntry) -> Void) {
        completion(base.createEntry(configuration: configuration))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerWidgetEntry>) -> Void) {
        let base = base
        let configuration = configuration
        Task {
            completion(await base.timeline(for: configuration, in: context))
        }
    }
}
