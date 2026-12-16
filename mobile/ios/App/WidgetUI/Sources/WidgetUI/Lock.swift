import SwiftUI
import WidgetKit
import WidgetModel

// Lock Screen widgets. One colour: the fill and the number carry the band. No status line; a missing value is "--".

enum Inline {
    static func text(_ kind: WidgetKind, _ m: Model) -> String {
        if m.link == .signedOut { return Copy.link(.signedOut)! }
        switch kind {
        case .planner: return Copy.inlinePlanner(m.clock(ms: m.peak?.bedtimeAt))
        default: return Copy.inlineToday(recovery: Fmt.percent(m.s?.recovery.value), strain: Fmt.one(m.s?.strain.value))
        }
    }

    static func icon(_ kind: WidgetKind) -> String { kind == .planner ? "moon" : "heart" }
}

struct InlineView: View {
    let kind: WidgetKind
    let m: Model

    var body: some View {
        Label(Inline.text(kind, m), systemImage: Inline.icon(kind))
    }
}

struct LockCircular: View {
    let kind: WidgetKind
    let m: Model

    var body: some View {
        let (fraction, text, notch, icon) = values
        ZStack {
            AccessoryWidgetBackground()
            LockGauge(fraction: fraction, notch: notch, lineWidth: 5).padding(5)
            NumberText(text: text, size: text.count > 3 ? 22 : 27).padding(.bottom, 3)
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 4)
        }
    }

    private var values: (Double?, String, Double?, String) {
        let s = m.s
        switch kind {
        case .strain:
            let notch = s?.strainTarget.map { ($0.low + $0.high) / 2 / 21 }
            return (s?.strain.value.map { $0 / 21 }, Fmt.one(s?.strain.value), notch, "waveform.path.ecg")
        case .energy:
            let v = s?.energy.value?.current
            return (v.map { $0 / 100 }, Fmt.percent(v), nil, "bolt")
        default:
            return (s?.recovery.value.map { $0 / 100 }, Fmt.percent(s?.recovery.value), nil, "heart")
        }
    }
}

struct TodayRectangular: View {
    let m: Model

    var body: some View {
        let s = m.s
        HStack(spacing: 7) {
            Column(name: Copy.Metric.sleep, text: Fmt.percent(s?.sleep.value), unit: "%", fraction: s?.sleep.value.map { $0 / 100 })
            Column(name: Copy.Metric.recovery, text: Fmt.percent(s?.recovery.value), unit: "%", fraction: s?.recovery.value.map { $0 / 100 })
            Column(
                name: Copy.Metric.strain, text: Fmt.one(s?.strain.value), unit: nil,
                fraction: s?.strain.value.map { $0 / 21 },
                notch: s?.strainTarget.map { ($0.low + $0.high) / 2 / 21 }
            )
        }
    }

    struct Column: View {
        let name: String
        let text: String
        let unit: String?
        let fraction: Double?
        var notch: Double? = nil

        var body: some View {
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(Typo.text(10, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                NumberText(text: text, unit: unit, size: 26)
                LockMeter(fraction: fraction, notch: notch)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct PlannerRectangular: View {
    let m: Model

    var body: some View {
        let p = m.s?.planner.value
        VStack(alignment: .leading, spacing: 1) {
            Label(Copy.suggestedBedtime, systemImage: "moon").font(Typo.text(11, .semibold)).lineLimit(1)
            NumberText(text: m.clock(ms: m.peak?.bedtimeAt), size: 30)
            Text(Copy.lockPlannerWake(m.clock(ms: p?.wakeAt), Fmt.hm(minutes: p?.needMin)))
                .font(Typo.text(11)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PulseAgeRectangular: View {
    let m: Model

    var body: some View {
        let pa = m.s?.pulseAge.value
        VStack(alignment: .leading, spacing: 1) {
            Text(Copy.Label.pulseAge).font(Typo.text(11, .semibold)).opacity(0.8)
            NumberText(text: Fmt.one(pa?.pulseAge), size: 30)
            Text(Copy.pulseAgeDelta(pa?.deltaYears)).font(Typo.text(11)).lineLimit(1).minimumScaleFactor(0.8).opacity(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
