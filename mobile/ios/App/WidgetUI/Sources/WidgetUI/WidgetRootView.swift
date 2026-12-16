import SwiftUI
import WidgetKit
import WidgetModel

public struct WidgetRootView: View {
    let kind: WidgetKind
    let snapshot: WidgetSnapshot
    @Environment(\.widgetFamily) private var family

    public init(kind: WidgetKind, snapshot: WidgetSnapshot) {
        self.kind = kind
        self.snapshot = snapshot
    }

    public var body: some View {
        WidgetBody(kind: kind, family: family, snapshot: snapshot)
            .containerBackground(for: .widget) {
                if family.isAccessory { Color.clear } else { Palette.background }
            }
    }
}

extension WidgetFamily {
    var isAccessory: Bool { self == .accessoryCircular || self == .accessoryRectangular || self == .accessoryInline }
}

/// The kind and family switch, with the family passed in so tests can render any of them.
struct WidgetBody: View {
    let kind: WidgetKind
    let family: WidgetFamily
    let snapshot: WidgetSnapshot

    var body: some View {
        let m = Model(snapshot)
        content(m)
            .foregroundStyle(Palette.text)
            .widgetURL(family == .systemMedium || family == .systemLarge ? nil : m.url(Dest.of(kind)))
            .dynamicTypeSize(...DynamicTypeSize.large)
    }

    @ViewBuilder private func content(_ m: Model) -> some View {
        switch (kind, family) {
        case (.recovery, .systemSmall): RecoverySmall(m: m)
        case (.strain, .systemSmall): StrainSmall(m: m)
        case (.energy, .systemSmall): EnergySmall(m: m)
        case (.sleep, .systemSmall): SleepSmall(m: m)
        case (.stress, .systemSmall): StressSmall(m: m)
        case (.planner, .systemSmall): PlannerSmall(m: m)
        case (.today, .systemMedium): TodayMedium(m: m)
        case (.energy, .systemMedium): EnergyMedium(m: m)
        case (.planner, .systemMedium): PlannerMedium(m: m)
        case (.recovery, .systemMedium): RecoveryMedium(m: m)
        case (.today, .systemLarge): TodayLarge(m: m)
        case (.recovery, .accessoryCircular), (.strain, .accessoryCircular), (.energy, .accessoryCircular): LockCircular(kind: kind, m: m)
        case (.today, .accessoryRectangular): TodayRectangular(m: m)
        case (.planner, .accessoryRectangular): PlannerRectangular(m: m)
        case (.pulseAge, .accessoryRectangular): PulseAgeRectangular(m: m)
        case (_, .accessoryInline): InlineView(kind: kind, m: m)
        default: Text("\(kind.rawValue) · \(snapshot.link.rawValue)")
        }
    }
}
