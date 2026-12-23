//
//  AndalusWidgetViews.swift
//  prayer_widgetExtension
//
//  أشكال تصميم «أندلسي»: عقد نعل الفرس وحجارته المتعاقبة. تُستعمل حين يكون
//  `palette.andalus` موجوداً، والتصميم الكلاسيكي لا يمرّ بها.
//

import SwiftUI
import WidgetKit

/// عقد نعل الفرس: الرأس دائرة نصف قطرها ١٧ في عرض ٣٤ فوق فتحة عرضها ٢٨؛
/// تطول الأرجل مع الارتفاع وتبقى الدائرة دائرة. نظير `HorseshoeArch` في التطبيق.
struct HorseshoeArchShape: InsettableShape {
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let box = rect.insetBy(dx: inset, dy: inset)
        guard box.width > 0, box.height > 0 else { return Path() }
        let k = min(box.width / 34, box.height / 38)
        let center = CGPoint(x: box.midX, y: box.minY + 17 * k)
        var path = Path()
        path.move(to: CGPoint(x: box.midX - 14 * k, y: box.maxY))
        path.addArc(center: center, radius: 17 * k,
                    startAngle: .radians(.pi - AndalusArc.close), endAngle: .radians(AndalusArc.close),
                    clockwise: false)
        path.addLine(to: CGPoint(x: box.midX + 14 * k, y: box.maxY))
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> HorseshoeArchShape {
        var shape = self
        shape.inset += amount
        return shape
    }
}

private enum AndalusArc {
    /// ما ينغلق من الدائرة تحت مركزها حتى فتحة العقد، بالراديان.
    static let close: CGFloat = 0.603
}

/// شريط بحجارة متعاقبة، يمتلئ من بداية السطر.
struct StoneBar: View {
    let fraction: Double
    let paint: AndalusPaint
    let track: Color
    var height: CGFloat = 9

    var body: some View {
        Canvas { context, size in
            let bar = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: size.height / 2)
            context.fill(bar, with: .color(track))
            let end = size.width * min(max(fraction.isFinite ? fraction : 0, 0), 1)
            guard end > 0 else { return }
            context.clip(to: bar)
            context.clip(to: Path(roundedRect: CGRect(x: 0, y: 0, width: end, height: size.height), cornerRadius: 3))
            let stone: CGFloat = 8
            for index in 0..<Int((end / stone).rounded(.up)) {
                context.fill(Path(CGRect(x: CGFloat(index) * stone, y: 0, width: stone, height: size.height)),
                             with: .color(index % 2 == 0 ? paint.coral : paint.coralStone))
            }
        }
        .flipsForRightToLeftLayoutDirection(true)
        .frame(height: height)
        .widgetAccentable()
    }
}

/// حلقة حجارة تمتلئ مع عقارب الساعة من الأعلى.
struct StoneRing: View {
    let fraction: Double
    let paint: AndalusPaint
    var stones = 28
    var thickness: CGFloat = 8

    var body: some View {
        Canvas { context, size in
            drawStones(context: &context, center: CGPoint(x: size.width / 2, y: size.height / 2),
                       radius: (min(size.width, size.height) - thickness) / 2, thickness: thickness,
                       start: -.pi / 2, sweep: 2 * .pi, stones: stones, fraction: fraction, paint: paint)
        }
        .widgetAccentable()
    }
}

private func drawStones(context: inout GraphicsContext, center: CGPoint, radius: CGFloat, thickness: CGFloat,
                        start: CGFloat, sweep: CGFloat, stones: Int, fraction: Double, paint: AndalusPaint) {
    guard radius > 0 else { return }
    func arc(_ from: CGFloat, _ to: CGFloat, _ color: Color) {
        var path = Path()
        path.addArc(center: center, radius: radius, startAngle: .radians(from), endAngle: .radians(to), clockwise: false)
        context.stroke(path, with: .color(color), lineWidth: thickness)
    }
    arc(start, start + sweep, paint.ring)
    let step = sweep / CGFloat(stones)
    for index in stride(from: 0, to: stones, by: 2) {
        arc(start + CGFloat(index) * step, start + CGFloat(index + 1) * step, paint.stone)
    }
    let done = sweep * min(max(fraction.isFinite ? fraction : 0, 0), 1)
    var from: CGFloat = 0
    var index = 0
    while from < done {
        arc(start + from, start + min(from + step, done), index % 2 == 0 ? paint.coral : paint.coralStone)
        from += step
        index += 1
    }
}

/// باب بعقد نعل الفرس: حجارة العقد شريط الوقت، والمحتوى في فتحته.
struct ArchGauge<Content: View>: View {
    let fraction: Double
    let paint: AndalusPaint
    @ViewBuilder let content: () -> Content

    /// سماكة الحجارة من نصف القطر.
    private static var band: CGFloat { 0.16 }

    var body: some View {
        ZStack {
            Canvas { context, size in
                let outer = min(size.width / 2, size.height / 1.72)
                let thickness = outer * Self.band
                let center = CGPoint(x: size.width / 2, y: outer)
                let inner = outer - thickness
                let foot = AndalusArc.close
                let spring = center.y + inner * sin(foot)
                let half = inner * cos(foot)

                // فتحة الباب: دائرة العقد ثم الجوانب إلى الأسفل.
                var door = Path()
                door.move(to: CGPoint(x: center.x - half, y: size.height))
                door.addArc(center: center, radius: inner + 0.5, startAngle: .radians(.pi - foot),
                            endAngle: .radians(foot), clockwise: false)
                door.addLine(to: CGPoint(x: center.x + half, y: size.height))
                door.closeSubpath()
                context.fill(door, with: .color(paint.door))

                // العمودان تحت طرفي العقد، وعلى كل واحد تاجه.
                for side in [CGFloat(-1), 1] {
                    let x = center.x + side * half
                    let shaft = CGRect(x: side < 0 ? x - thickness * 0.8 : x, y: spring,
                                       width: thickness * 0.8, height: size.height - spring)
                    context.fill(Path(shaft), with: .color(paint.stone))
                    let cap = CGRect(x: side < 0 ? x - thickness * 1.15 : x - thickness * 0.1, y: spring + thickness * 0.35,
                                     width: thickness * 1.25, height: thickness * 0.5)
                    context.fill(Path(roundedRect: cap, cornerRadius: 1.5), with: .color(paint.capital))
                }
                drawStones(context: &context, center: center, radius: outer - thickness / 2, thickness: thickness,
                           start: .pi - foot, sweep: .pi + 2 * foot, stones: 19, fraction: fraction, paint: paint)
            }
            .flipsForRightToLeftLayoutDirection(true)
            .widgetAccentable()
            content()
        }
        .accessibilityElement(children: .combine)
    }
}

/// أرضية التصميم الأندلسي: تدرّج هادئ، ومعه بائكة خافتة حيث لا عقود في المحتوى.
struct AndalusBackdrop: View {
    let paint: AndalusPaint
    let background: Color
    var arcade = false

    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [paint.sky, background], startPoint: .top, endPoint: .bottom)
            if arcade {
                Canvas { context, size in
                    let height = size.height * 0.62
                    let count = max(3, (size.width / (height * 0.82)).rounded())
                    let bay = size.width / count
                    var wall = Path(CGRect(x: 0, y: size.height - height, width: size.width, height: height))
                    for index in 0..<Int(count) {
                        wall.addPath(HorseshoeArchShape().path(in: CGRect(
                            x: CGFloat(index) * bay + bay * 0.09, y: size.height - height + bay * 0.13,
                            width: bay * 0.82, height: height)))
                    }
                    context.fill(wall, with: .linearGradient(
                        Gradient(colors: [paint.arcade.opacity(0), paint.arcade]),
                        startPoint: CGPoint(x: 0, y: size.height - height),
                        endPoint: CGPoint(x: 0, y: size.height - height * 0.55)), style: FillStyle(eoFill: true))
                }
            }
        }
    }
}

extension WidgetPalette {
    /// أرضية الودجت في التصميمين.
    @ViewBuilder
    func backdrop(arcade: Bool = false) -> some View {
        if let andalus, isFullColor {
            AndalusBackdrop(paint: andalus, background: background, arcade: arcade)
        } else {
            background
        }
    }
}

// MARK: - الصغيرة

/// نظير `SmallStandardView`: العقد شريط الوقت، وفي فتحته الصلاة القادمة والعدّاد.
struct AndalusSmallView: View {
    let schedule: PrayerSchedule
    let palette: WidgetPalette
    let paint: AndalusPaint
    let showCountdown: Bool

    var body: some View {
        let next = schedule.headline
        ArchGauge(fraction: schedule.progress, paint: paint) {
            VStack(spacing: 1) {
                if let label = schedule.ramadanLabel {
                    Text(label).widgetFont(11).foregroundStyle(palette.secondary)
                } else {
                    PrayerSymbol(kind: next.kind, palette: palette)
                }
                Text(next.name)
                    .widgetFont(25, .bold)
                    .widgetMinScale(0.6)
                    .widgetAccentable()
                Text(schedule.headlineTime)
                    .widgetFont(14)
                    .foregroundStyle(palette.secondary)
                    .widgetMinScale(0.8)
                if showCountdown {
                    countdownText(to: next.date, lang: schedule.lang, prefix: false)
                        .widgetFont(17, .semibold)
                        .monospacedDigit()
                        .multilineTextAlignment(.center)
                        .foregroundStyle(palette.accent)
                        .widgetMinScale(0.7)
                        .widgetAccentable()
                        .padding(.top, 3)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, 22)
            .padding(.top, 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
