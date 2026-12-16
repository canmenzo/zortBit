import SwiftUI
import WidgetModel

// Home Screen small widgets. The system's content margins pad them; layouts follow design B.

extension View {
    /// Fades last-known values while the widget's data may be out of date.
    func faded(_ m: Model) -> some View { opacity(m.dimmed ? 0.5 : 1) }
}

/// A caps label that gains "· GEÇİCİ" while its metric is provisional.
func label<T>(_ base: String, _ metric: WidgetModel.Metric<T>?) -> String {
    guard provisional(metric) else { return base }
    return "\(base) · \(Copy.provisional.uppercased(with: Locale(identifier: "tr_TR")))"
}

/// A value is on screen and still provisional.
func provisional<T>(_ metric: WidgetModel.Metric<T>?) -> Bool {
    metric?.value != nil && metric?.provisional == true
}

/// Label inside a ring: the metric name, with "GEÇİCİ" on its own line while provisional.
struct RingLabel: View {
    let base: String
    let provisional: Bool

    var body: some View {
        VStack(spacing: 1) {
            Caps(text: base, size: 10, color: Palette.secondary)
            if provisional {
                Caps(text: Copy.provisional.uppercased(with: Locale(identifier: "tr_TR")), size: 9, color: Palette.muted)
            }
        }
    }
}

/// The bottom line of a small widget: the status when there is one, else the widget's own footer.
struct Footer<Content: View>: View {
    let status: Status?
    @ViewBuilder let content: Content

    var body: some View {
        Group {
            if let status { StatusLine(status: status) } else { content }
        }
        .frame(height: 18)
    }
}

/// "HRV 64" with the number in the numeral face.
struct Pair: View {
    let name: String
    let value: String
    var unit: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(name).font(Typo.text(12)).foregroundStyle(Palette.secondary)
            NumberText(text: value, unit: unit, size: 15)
        }
    }
}

struct RecoverySmall: View {
    let m: Model

    var body: some View {
        let r = m.s?.recovery
        VStack(spacing: 0) {
            ZStack {
                ScoreRing(fraction: r?.value.map { $0 / 100 }, color: Palette.band(r?.value), lineWidth: 7)
                VStack(spacing: 4) {
                    NumberText(text: Fmt.percent(r?.value), unit: "%", size: 36)
                    RingLabel(base: Copy.Label.recovery, provisional: provisional(r))
                }
                .padding(.horizontal, 10)
            }
            .frame(width: 108, height: 108)
            .faded(m)
            Spacer(minLength: 0)
            Footer(status: m.status(metric: missing(r), short: true)) {
                HStack(spacing: 14) {
                    Pair(name: Copy.Metric.hrv, value: Fmt.percent(m.s?.hrv.value))
                    Pair(name: Copy.Metric.rhr, value: Fmt.percent(m.s?.rhr.value))
                }
                .faded(m)
            }
        }
    }
}

struct StrainSmall: View {
    let m: Model

    var body: some View {
        let st = m.s?.strain
        VStack(spacing: 0) {
            ZStack {
                StrainRing(value: st?.value, target: m.s?.strainTarget, lineWidth: 7)
                VStack(spacing: 4) {
                    NumberText(text: Fmt.one(st?.value), size: 36)
                    RingLabel(base: Copy.Label.strain, provisional: provisional(st))
                }
                .padding(.horizontal, 10)
            }
            .frame(width: 108, height: 108)
            .faded(m)
            Spacer(minLength: 0)
            Footer(status: m.status(metric: missing(st), short: true)) {
                Text(Self.targetLine(st?.value, m.s?.strainTarget))
                    .font(Typo.text(12)).foregroundStyle(Palette.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    .faded(m)
            }
        }
    }

    static func targetLine(_ value: Double?, _ target: WidgetSummary.Target?) -> String {
        guard let target, let value else { return Copy.strainTargetOnly(Fmt.one(target?.high)) }
        if value > target.high { return Copy.strainOver(high: Fmt.one(target.high)) }
        if value >= target.low { return Copy.strainInRange }
        return Copy.strainTarget(high: Fmt.one(target.high), left: Fmt.one(target.high - value))
    }
}

struct EnergySmall: View {
    let m: Model

    var body: some View {
        let e = m.s?.energy
        VStack(alignment: .leading, spacing: 0) {
            Caps(text: label(Copy.Label.energy, e), color: Palette.muted)
            Spacer(minLength: 0)
            Group {
                NumberText(text: Fmt.percent(e?.value?.current), unit: "%", size: 40)
                DashedBar(fraction: e?.value.map { $0.current / 100 }, color: Palette.band(e?.value?.current)).padding(.top, 8)
            }
            .faded(m)
            Spacer(minLength: 0)
            Footer(status: m.status(metric: missing(e), short: true)) {
                Text(Copy.energyStart(Fmt.percent(e?.value?.startLevel), m.clock(ms: e?.value?.startAt)))
                    .font(Typo.text(12)).foregroundStyle(Palette.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    .faded(m)
            }
            EnergyDeltas(energy: e?.value).faded(m)
        }
    }
}

/// "Dolan +4   Harcanan −28".
struct EnergyDeltas: View {
    let energy: WidgetSummary.Energy?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Copy.charged).fixedSize()
                NumberText(text: Fmt.signed(energy?.charged), size: 14, color: Palette.optimal)
            }
            Spacer(minLength: 6)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Copy.drained).fixedSize()
                NumberText(text: Fmt.signed(energy?.drained), size: 14, color: Palette.warning)
            }
        }
        .font(Typo.text(11))
        .foregroundStyle(Palette.muted)
        .lineLimit(1)
    }
}

struct SleepSmall: View {
    let m: Model

    var body: some View {
        let asleep = m.s?.asleepMin
        let perf = m.s?.sleep
        VStack(alignment: .leading, spacing: 0) {
            Caps(text: label(Copy.Label.sleep, perf), color: Palette.muted)
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 2) {
                NumberText(text: Fmt.hm(minutes: asleep?.value), size: 40)
                Text(Copy.sleepPerformance(Fmt.percent(perf?.value)))
                    .font(Typo.text(13, .semibold)).foregroundStyle(Palette.sleep).lineLimit(1)
            }
            .faded(m)
            Spacer(minLength: 0)
            Footer(status: m.status(metric: missing(asleep) ?? missing(perf), short: true)) {
                Text(Copy.bedtimeTonight(m.clock(ms: m.peak?.bedtimeAt)))
                    .font(Typo.text(12)).foregroundStyle(Palette.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    .faded(m)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StressSmall: View {
    let m: Model

    var body: some View {
        let st = m.s?.stress
        VStack(spacing: 0) {
            Caps(text: label(Copy.Label.stress, st), color: Palette.muted).frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            ZStack {
                StressGauge(value: st?.value?.value, size: 92)
                VStack(spacing: 4) {
                    NumberText(text: Fmt.one(st?.value?.value), size: 30)
                    Caps(text: Copy.stressLevel(st?.value?.level).uppercased(with: Locale(identifier: "tr_TR")), color: Palette.stress(st?.value?.level))
                }
                .padding(.top, 6)
            }
            .faded(m)
            Spacer(minLength: 0)
            Footer(status: m.status(metric: missing(st), short: true)) {
                Text(st?.value?.dayAverage == true ? Copy.stressDayAverage : Copy.stressUpdated(m.clock(ms: st?.value?.at)))
                    .font(Typo.text(12)).foregroundStyle(Palette.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    .faded(m)
            }
        }
    }
}

struct PlannerSmall: View {
    let m: Model

    var body: some View {
        let p = m.s?.planner
        VStack(alignment: .leading, spacing: 0) {
            Caps(text: label(Copy.Label.planner, p), color: Palette.muted)
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 2) {
                Footer(status: m.status(metric: missing(p), short: true)) {
                    HStack {
                        Text(Copy.suggestedBedtime).font(Typo.text(12)).foregroundStyle(Palette.secondary)
                        Spacer(minLength: 4)
                        Text(Copy.plan(m.peak?.key))
                            .font(.system(size: 11, weight: .bold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Palette.chip, in: RoundedRectangle(cornerRadius: 6))
                    }
                    .lineLimit(1)
                }
                NumberText(text: m.clock(ms: m.peak?.bedtimeAt), size: 40).faded(m)
            }
            Spacer(minLength: 0)
            VStack(spacing: 4) {
                Row(name: Copy.usualWake, value: m.clock(ms: p?.value?.wakeAt))
                Row(name: Copy.sleepNeed, value: Fmt.hm(minutes: p?.value?.needMin))
            }
            .padding(.top, 8)
            .overlay(alignment: .top) { Rectangle().fill(Palette.hairline).frame(height: 1) }
            .faded(m)
        }
    }

    struct Row: View {
        let name: String
        let value: String

        var body: some View {
            HStack {
                Text(name).font(Typo.text(12)).foregroundStyle(Palette.secondary).lineLimit(1)
                Spacer(minLength: 4)
                NumberText(text: value, size: 14)
            }
        }
    }
}
