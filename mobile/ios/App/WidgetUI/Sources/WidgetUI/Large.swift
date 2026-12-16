import SwiftUI
import WidgetModel

struct TodayLarge: View {
    let m: Model

    var body: some View {
        let s = m.s
        VStack(spacing: 0) {
            Header(m: m)
            Spacer(minLength: 0)
            ThreeDials(m: m)
            Spacer(minLength: 0)
            Group {
                Link(destination: m.url(.home)) {
                    Tile {
                        HStack {
                            Caps(text: label(Copy.Label.energy, s?.energy), color: Palette.muted)
                            Spacer(minLength: 8)
                            NumberText(text: Fmt.percent(s?.energy.value?.current), unit: "%", size: 22)
                        }
                        DashedBar(fraction: s?.energy.value.map { $0.current / 100 }, color: Palette.band(s?.energy.value?.current))
                    }
                }
                Spacer(minLength: 8)
                HStack(spacing: 8) {
                    Link(destination: m.url(.monitor)) { MonitorTile(monitor: s?.monitor.value) }
                    Link(destination: m.url(.stress)) { StressTile(m: m) }
                }
                Spacer(minLength: 0)
                Link(destination: m.url(.sleep)) {
                    HStack(spacing: 6) {
                        Image(systemName: "moon").resizable().scaledToFit().frame(width: 14, height: 14)
                        Text(Copy.suggestedBedtime)
                        Spacer(minLength: 8)
                        NumberText(text: m.clock(ms: m.peak?.bedtimeAt), size: 15)
                    }
                    .font(Typo.text(12))
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(1)
                }
            }
            .faded(m)
        }
    }
}

struct Tile<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.tile, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// A small coloured badge and two lines of text, as in the Health and Stress Monitor tiles.
struct TileRow<Badge: View>: View {
    let tint: Color
    let title: String
    let detail: String
    @ViewBuilder let badge: Badge

    var body: some View {
        HStack(spacing: 8) {
            badge
                .frame(width: 32, height: 28)
                .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(Typo.text(12, .bold)).foregroundStyle(tint)
                Text(detail).font(Typo.text(12)).foregroundStyle(Palette.secondary)
            }
            .lineLimit(1)
        }
    }
}

struct MonitorTile: View {
    let monitor: WidgetSummary.Monitor?

    var body: some View {
        let flagged = (monitor?.flagged ?? 0) > 0
        let tint = monitor == nil ? Palette.muted : flagged ? Palette.warning : Palette.optimal
        Tile {
            Caps(text: Copy.Label.monitor, color: Palette.muted).minimumScaleFactor(0.7)
            TileRow(
                tint: tint,
                title: monitor.map { flagged ? Copy.monitorOut($0.flagged) : Copy.monitorInRange } ?? Fmt.dash,
                detail: monitor.map { Copy.monitorCount(String($0.inRange), String($0.total)) } ?? Fmt.dash
            ) {
                Image(systemName: monitor == nil ? "minus" : flagged ? "exclamationmark" : "checkmark")
                    .font(.system(size: 14, weight: .bold))
            }
        }
    }
}

struct StressTile: View {
    let m: Model

    var body: some View {
        let st = m.s?.stress.value
        Tile {
            Caps(text: label(Copy.Label.stress, m.s?.stress), color: Palette.muted).minimumScaleFactor(0.7)
            TileRow(
                tint: Palette.stress(st?.level),
                title: Copy.stressLevel(st?.level),
                detail: st?.dayAverage == true ? Copy.stressDayAverage : m.clock(ms: st?.at)
            ) {
                Text(Fmt.one(st?.value)).font(Typo.num(17))
            }
        }
    }
}
