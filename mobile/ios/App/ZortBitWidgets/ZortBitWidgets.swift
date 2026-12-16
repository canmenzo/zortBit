import SwiftUI
import WidgetData
import WidgetKit
import WidgetModel
import WidgetUI

// Glue only: data comes from WidgetData, every view from WidgetUI.

struct Entry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct Provider: TimelineProvider {
    /// Widgets on screen share one fetch every 10 minutes at most.
    private let maxAge: TimeInterval = 600

    func placeholder(in context: Context) -> Entry {
        Entry(date: Date(), snapshot: Samples.Snapshots.normal)
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        if context.isPreview { return completion(placeholder(in: context)) }
        Task { completion(Entry(date: Date(), snapshot: await SummaryLoader.load(maxAge: maxAge))) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task {
            let now = Date()
            let plan = TimelinePlan.make(await SummaryLoader.load(now: now, maxAge: maxAge), now: now)
            completion(Timeline(entries: plan.entries.map { Entry(date: $0.0, snapshot: $0.1) }, policy: .after(plan.reloadAfter)))
        }
    }
}

private func configuration(_ kind: WidgetKind) -> some WidgetConfiguration {
    StaticConfiguration(kind: "zortbit.\(kind.rawValue)", provider: Provider()) { entry in
        WidgetRootView(kind: kind, snapshot: entry.snapshot)
    }
    .configurationDisplayName(kind.displayName)
    .description(kind.blurb)
    .supportedFamilies(kind.families)
}

struct RecoveryWidget: Widget { var body: some WidgetConfiguration { configuration(.recovery) } }
struct StrainWidget: Widget { var body: some WidgetConfiguration { configuration(.strain) } }
struct EnergyWidget: Widget { var body: some WidgetConfiguration { configuration(.energy) } }
struct SleepWidget: Widget { var body: some WidgetConfiguration { configuration(.sleep) } }
struct StressWidget: Widget { var body: some WidgetConfiguration { configuration(.stress) } }
struct PlannerWidget: Widget { var body: some WidgetConfiguration { configuration(.planner) } }
struct TodayWidget: Widget { var body: some WidgetConfiguration { configuration(.today) } }
struct PulseAgeWidget: Widget { var body: some WidgetConfiguration { configuration(.pulseAge) } }

@main
struct ZortBitWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        RecoveryWidget()
        StrainWidget()
        EnergyWidget()
        SleepWidget()
        StressWidget()
        PlannerWidget()
        PulseAgeWidget()
    }
}
