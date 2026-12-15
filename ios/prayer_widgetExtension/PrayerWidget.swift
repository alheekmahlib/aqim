//
//  PrayerWidget.swift
//  prayer_widgetExtension
//

import WidgetKit
import SwiftUI

@available(iOS 17.0, *)
struct prayer_widget: Widget {
    // تحذير: لا تُغيّر هذه القيمة! تغييرها يحذف الـ widget من شاشات المستخدمين
    // WARNING: Do NOT change this value! Changing it removes the widget from users' screens
    let kind: String = "prayerWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: ConfigurationAppIntent.self, provider: Provider()) { entry in
            prayer_widgetExtensionEntryView(entry: entry)
        }
        .configurationDisplayName("أوقات الصلاة")
        .description("الصلاة القادمة والعدّ التنازلي وأوقات اليوم. اختر نمط العرض من «تعديل الأداة».")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryCircular, .accessoryInline
        ])
    }
}

// ودجت الفجر صارت نمط عرض («الفجر») داخل prayerWidget، فلا kind مستقل لها.
