//
//  prayer_widgetExtensionBundle.swift
//  prayer_widgetExtension
//
//  Created by Hawazen Mahmood on 11/15/25.
//

import WidgetKit
import SwiftUI

@available(iOS 17.0, *)
@main
struct prayer_widgetExtensionBundle: WidgetBundle {
    var body: some Widget {
        prayer_widget()
        HijriWidget()
        PrayerLogWidget()
        // Live Activity للعدّ التنازلي (شاشة القفل + الجزيرة الديناميكية)
        PrayerLiveActivity()
    }
}
