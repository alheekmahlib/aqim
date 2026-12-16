//
//  WidgetSharedDefaults.swift
//  prayer_widget
//
//  مخزن الودجات المشترك في macOS. ملفات الودجت نفسها مشتركة مع iOS
//  (ios/prayer_widgetExtension)، وتقرأ كل مفاتيحها عبر sharedWidgetDefaults().
//
//  التطبيق في macOS يكتب كل مفتاح في UserDefaults المجموعة وفي ملف
//  widget_payload.json داخل حاوية App Group (AppDelegate.swift)، لأن قراءة
//  UserDefaults المجموعة من الودجت قد تعود فارغة في بعض أجهزة macOS. فالملف
//  مقدَّم في القراءة، وكل كتابة من الودجت (سجلّ الصلوات) تصل إلى الاثنين.
//

import Foundation

private let sharedPayloadFileName = "widget_payload.json"

func sharedWidgetDefaults() -> UserDefaults? {
    PayloadBackedDefaults(suiteName: widgetAppGroupId)
}

final class PayloadBackedDefaults: UserDefaults {
    private var payload: [String: Any]
    private let fileURL: URL?

    override init?(suiteName suitename: String?) {
        fileURL = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: widgetAppGroupId)?
            .appendingPathComponent(sharedPayloadFileName)
        payload = Self.readPayload(fileURL)
        super.init(suiteName: suitename)
    }

    private static func readPayload(_ url: URL?) -> [String: Any] {
        guard let url, let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return [:] }
        return object
    }

    // MARK: - القراءة: الملف أولاً، ثم UserDefaults

    override func object(forKey defaultName: String) -> Any? {
        switch payload[defaultName] {
        case nil, is NSNull: break
        case let text as String where text.isEmpty: break
        case let value?: return value
        }
        return super.object(forKey: defaultName)
    }

    override func string(forKey defaultName: String) -> String? {
        switch object(forKey: defaultName) {
        case let text as String: return text
        case let number as NSNumber: return number.stringValue
        default: return nil
        }
    }

    override func integer(forKey defaultName: String) -> Int {
        switch object(forKey: defaultName) {
        case let number as NSNumber: return number.intValue
        case let text as String: return Int(text) ?? 0
        default: return 0
        }
    }

    override func bool(forKey defaultName: String) -> Bool {
        switch object(forKey: defaultName) {
        case let number as NSNumber: return number.boolValue
        case let text as String: return text == "true" || text == "1"
        default: return false
        }
    }

    // MARK: - الكتابة: في الاثنين

    override func set(_ value: Any?, forKey defaultName: String) {
        super.set(value, forKey: defaultName)
        updatePayload { $0[defaultName] = value }
    }

    override func removeObject(forKey defaultName: String) {
        super.removeObject(forKey: defaultName)
        updatePayload { $0[defaultName] = nil }
    }

    /// يقرأ الملف من جديد قبل الكتابة، فلا يمحو ما كتبه التطبيق بعد فتح هذا المخزن.
    private func updatePayload(_ change: (inout [String: Any]) -> Void) {
        guard let fileURL else { return }
        var current = Self.readPayload(fileURL)
        change(&current)
        guard JSONSerialization.isValidJSONObject(current),
              let data = try? JSONSerialization.data(withJSONObject: current)
        else { return }
        try? data.write(to: fileURL, options: .atomic)
        payload = current
    }
}
