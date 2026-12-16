import SwiftUI
import WidgetModel

// Home Screen medium and large widgets. Each region is a Link to its own screen.

/// Date or status on the left, sync time on the right.
struct Header: View {
    let m: Model

    var body: some View {
        let status = m.status(metric: m.dialsReason)
        HStack(spacing: 8) {
            if let status {
                StatusLine(status: status)
            } else {
                HStack(spacing: 6) {
                    Mark()
                    Text(Fmt.day(m.s?.day))
                }
                .foregroundStyle(Palette.secondary)
            }
            Spacer(minLength: 8)
            if let trailing = status == nil ? m.synced : status?.trailing {
                Text(trailing)
                    .fontWeight(m.link == .signedOut ? .semibold : .medium)
                    .foregroundStyle(m.link == .signedOut ? Palette.text : m.syncStale ? Palette.warning : Palette.muted)
            }
        }
        .font(Typo.text(12))
        .lineLimit(1)
    }
}

/// Ring with a number inside and a caps label under it.
struct Dial<Ring: View>: View {
    let text: String
    var unit: String? = nil
    let label: String
    @ViewBuilder let ring: Ring

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                ring
                NumberText(text: text, unit: unit, size: 28)
            }
            .frame(width: 88, height: 88)
            Caps(text: label).minimumScaleFactor(0.6).frame(maxWidth: 104)
        }
    }
}

/// Sleep, Recovery and Strain dials, each opening its screen.
struct ThreeDials: View {
    let m: Model

    var body: some View {
        let s = m.s
        HStack(spacing: 0) {
            Link(destination: m.url(.sleep)) {
                Dial(text: Fmt.percent(s?.sleep.value), unit: "%", label: label(Copy.Label.sleep, s?.sleep)) {
                    ScoreRing(fraction: s?.sleep.value.map { $0 / 100 }, color: Palette.sleep)
                }
            }
            .frame(maxWidth: .infinity)
            Link(destination: m.url(.recovery)) {
                Dial(text: Fmt.percent(s?.recovery.value), unit: "%", label: label(Copy.Label.recovery, s?.recovery)) {
                    ScoreRing(fraction: s?.recovery.value.map { $0 / 100 }, color: Palette.band(s?.recovery.value))
                }
            }
            .frame(maxWidth: .infinity)
            Link(destination: m.url(.strain)) {
                Dial(text: Fmt.one(s?.strain.value), label: label(Copy.Label.strain, s?.strain)) {
                    StrainRing(value: s?.strain.value, target: s?.strainTarget)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .faded(m)
    }
}

struct TodayMedium: View {
    let m: Model

    var body: some View {
        VStack(spacing: 0) {
            Header(m: m)
            Spacer(minLength: 0)
            ThreeDials(m: m)
        }
    }
}

struct EnergyMedium: View {
    let m: Model

    var body: some View {
        let e = m.s?.energy
        let status = m.status(metric: missing(e))
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                Caps(text: label(Copy.Label.energy, e), color: Palette.muted)
                Spacer(minLength: 0)
                Group {
                    NumberText(text: Fmt.percent(e?.value?.current), unit: "%", size: 44)
                    Spacer(minLength: 0)
                    DashedBar(fraction: e?.value.map { $0.current / 100 }, color: Palette.band(e?.value?.current))
                    Spacer(minLength: 0)
                    EnergyDeltas(energy: e?.value)
                }
                .faded(m)
            }
            .frame(width: 136)
            VStack(alignment: .leading, spacing: 6) {
                if let status { StatusLine(status: status) }
                EnergyCurve(energy: e?.value, end: curveEnd(e?.value), zone: m.zone).faded(m)
            }
        }
    }

    /// Wake to tonight's bedtime, or 16 hours after wake when there is no plan.
    private func curveEnd(_ energy: WidgetSummary.Energy?) -> Double {
        guard let energy else { return 0 }
        let last = energy.curve.last?.t ?? energy.startAt
        if let bed = m.peak?.bedtimeAt, bed > last { return bed }
        return max(energy.startAt + 16 * 3_600_000, last)
    }
}

struct PlannerMedium: View {
    let m: Model

    var body: some View {
        let p = m.s?.planner
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if let status = m.status(metric: missing(p)) {
                    StatusLine(status: status)
                } else {
                    HStack {
                        Caps(text: label(Copy.Label.planner, p), color: Palette.muted)
                        Spacer(minLength: 8)
                        Text(Copy.need(Fmt.hm(minutes: p?.value?.needMin))).font(Typo.text(12)).foregroundStyle(Palette.muted)
                    }
                }
            }
            .frame(height: 18)
            Spacer(minLength: 0)
            HStack(alignment: .lastTextBaseline, spacing: 24) {
                Clock(value: m.clock(ms: m.peak?.bedtimeAt), caption: Copy.bedtime)
                Clock(value: m.clock(ms: p?.value?.wakeAt), caption: Copy.wake)
                Spacer(minLength: 0)
                Text(Copy.plan(m.peak?.key))
                    .font(.system(size: 11, weight: .bold))
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Palette.chip, in: RoundedRectangle(cornerRadius: 6))
            }
            .faded(m)
            Spacer(minLength: 0)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.sleepDeep)
                    Capsule().fill(Palette.sleep).frame(width: geo.size.width * min(m.peak?.share ?? 0, 1)).widgetAccentable()
                }
            }
            .frame(height: 8)
            .faded(m)
        }
    }

    struct Clock: View {
        let value: String
        let caption: String

        var body: some View {
            VStack(alignment: .leading, spacing: 2) {
                NumberText(text: value, size: 34)
                Text(caption).font(Typo.text(12)).foregroundStyle(Palette.muted)
            }
        }
    }
}

struct RecoveryMedium: View {
    let m: Model

    var body: some View {
        let r = m.s?.recovery
        HStack(spacing: 16) {
            ZStack {
                ScoreRing(fraction: r?.value.map { $0 / 100 }, color: Palette.band(r?.value), lineWidth: 7)
                VStack(spacing: 4) {
                    NumberText(text: Fmt.percent(r?.value), unit: "%", size: 36)
                    Caps(text: label(Copy.Label.recovery, r), size: 10, color: Palette.secondary).minimumScaleFactor(0.6)
                }
                .padding(.horizontal, 10)
            }
            .frame(width: 120, height: 120)
            .faded(m)
            VStack(alignment: .leading, spacing: 8) {
                Group {
                    if let status = m.status(metric: missing(r)) {
                        StatusLine(status: status)
                    } else {
                        Text(Copy.band(r?.value) ?? Fmt.dash).font(Typo.text(15, .bold)).lineLimit(1).faded(m)
                    }
                }
                .frame(height: 20)
                Group {
                    Caps(text: Copy.Label.week, size: 10, color: Palette.muted)
                    WeekBars(values: (m.s?.recoveryWeek ?? []).map(\.value)).frame(height: 54)
                    HStack(spacing: 14) {
                        Pair(name: Copy.Metric.hrv, value: Fmt.percent(m.s?.hrv.value))
                        Pair(name: Copy.Metric.rhr, value: Fmt.percent(m.s?.rhr.value))
                    }
                }
                .faded(m)
            }
        }
    }
}
