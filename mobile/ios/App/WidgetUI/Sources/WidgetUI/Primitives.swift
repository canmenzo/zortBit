import SwiftUI
import WidgetKit
import WidgetModel

extension View {
    /// Reports this view's frame to Probe.frame, so tests can check that layout never moves.
    func probed(_ name: String) -> some View {
        background(GeometryReader { g in
            let _ = Probe.frame?(name, g.frame(in: .global))
            Color.clear
        })
    }
}

// Ring geometry from the canvases: a 360-unit circle with an 8-unit gap centred at 12 o'clock,
// so the arc starts 4 degrees past the top and 352 units are drawable.
private let ringSpan = 352.0 / 360.0
private let strainMax = 21.0

/// Arc on a ring of `ringSpan`, from `a` to `b` as fractions of the drawable span.
private struct RingArc: View {
    let from: Double
    let to: Double
    let color: Color
    let lineWidth: CGFloat

    var body: some View {
        Circle()
            .inset(by: lineWidth / 2)
            .trim(from: max(0, from) * ringSpan, to: min(1, to) * ringSpan)
            .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
            .rotationEffect(.degrees(-86))
    }
}

/// The app's dial ring. `fraction` is 0...1, nil draws the empty track.
struct ScoreRing: View {
    @Environment(\.widgetRenderingMode) private var mode
    let fraction: Double?
    let color: Color
    var lineWidth: CGFloat = 6

    var body: some View {
        ZStack {
            RingArc(from: 0, to: 1, color: Palette.track(mode), lineWidth: lineWidth)
            if let fraction, fraction > 0 {
                RingArc(from: 0, to: fraction, color: color, lineWidth: lineWidth).widgetAccentable()
            }
        }
        .probed("ScoreRing")
    }
}

/// Strain ring: value on 0...21, the target range in grey and a white notch at the target's middle.
struct StrainRing: View {
    @Environment(\.widgetRenderingMode) private var mode
    let value: Double?
    let target: WidgetSummary.Target?
    var lineWidth: CGFloat = 6

    var body: some View {
        ZStack {
            RingArc(from: 0, to: 1, color: Palette.track(mode), lineWidth: lineWidth)
            if let target {
                RingArc(from: target.low / strainMax, to: target.high / strainMax, color: Palette.target, lineWidth: lineWidth)
            }
            if let value, value > 0 {
                RingArc(from: 0, to: value / strainMax, color: Palette.strain, lineWidth: lineWidth).widgetAccentable()
            }
            if let target {
                let mid = (target.low + target.high) / 2 / strainMax
                RingArc(from: mid - 0.005, to: mid + 0.005, color: .white, lineWidth: lineWidth)
            }
        }
        .probed("StrainRing")
    }
}

/// Big number with a smaller unit, as "72%" on the canvases. A missing value is "--" in the muted tone.
struct NumberText: View {
    let text: String
    var unit: String? = nil
    let size: CGFloat
    var color: Color = Palette.text

    var body: some View {
        let missing = text == Fmt.dash
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(text).font(Typo.num(size))
            if let unit, !missing { Text(unit).font(Typo.num(size * 0.55)) }
        }
        .foregroundStyle(missing ? Palette.muted : color)
        .lineLimit(1)
        .fixedSize()
    }
}

/// Spaced capitals: "RECOVERY", "ENERGY BANK".
struct Caps: View {
    let text: String
    var size: CGFloat = 11
    var color: Color = Palette.text

    var body: some View {
        Text(text).font(.system(size: size, weight: .bold)).tracking(size * 0.1).foregroundStyle(color).lineLimit(1)
    }
}

/// Energy Bank's dashed bar: 2 on, 4 off, filled up to `fraction`.
struct DashedBar: View {
    @Environment(\.widgetRenderingMode) private var mode
    let fraction: Double?
    let color: Color
    var height: CGFloat = 20

    var body: some View {
        let track = Palette.track(mode)
        Canvas { ctx, size in
            let fill = (fraction ?? 0) * size.width
            var x: CGFloat = 0
            while x + 2 <= size.width {
                let tick = Path(CGRect(x: x, y: 0, width: 2, height: size.height))
                ctx.fill(tick, with: .color(x < fill ? color : track))
                x += 6
            }
        }
        .frame(height: height)
        .widgetAccentable()
        .probed("DashedBar")
    }
}

/// Stress Monitor gauge: a 250 degree arc on 0...3, blue to green to yellow to orange, with a needle.
struct StressGauge: View {
    let value: Double?
    var size: CGFloat = 96

    var body: some View {
        let stroke = size * 5 / 96
        ZStack {
            Circle()
                .inset(by: size * 3 / 96 + stroke / 2)
                .trim(from: 0, to: 250.0 / 360.0)
                .stroke(
                    AngularGradient(
                        stops: [
                            .init(color: Palette.stressLow, location: 0),
                            .init(color: Palette.stressMedium, location: 0.5),
                            .init(color: Palette.recoveryYellow, location: 0.78),
                            .init(color: Palette.stressHigh, location: 1),
                        ],
                        center: .center, startAngle: .degrees(0), endAngle: .degrees(250)
                    ),
                    lineWidth: stroke
                )
                .rotationEffect(.degrees(145))
                .opacity(value == nil ? 0.35 : 1)
            if let value {
                Capsule()
                    .fill(LinearGradient(stops: [.init(color: .white, location: 0.4), .init(color: .white.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom))
                    .frame(width: 3, height: size * 20 / 96)
                    .offset(y: -size / 2 + size * 10 / 96)
                    .rotationEffect(.degrees(-125 + min(max(value / 3, 0), 1) * 250))
            }
        }
        .frame(width: size, height: size)
        .probed("StressGauge")
    }
}

/// Energy Bank's day curve: wake to `end`, band-coloured line, soft fill, dotted projection at the current level.
struct EnergyCurve: View {
    let energy: WidgetSummary.Energy?
    let end: Double
    let zone: String

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let plotH = geo.size.height - 22
            let top: CGFloat = 8
            let y = { (v: Double) in top + (plotH - top) * (1 - CGFloat(min(max(v, 0), 100)) / 100) }
            ZStack(alignment: .topLeading) {
                Path { p in
                    for v in [100.0, 50, 0] {
                        p.move(to: CGPoint(x: 0, y: y(v)))
                        p.addLine(to: CGPoint(x: w, y: y(v)))
                    }
                }
                .stroke(Palette.hairline, lineWidth: 1)
                if let energy, energy.curve.first != nil, let last = energy.curve.last {
                    let span = max(end - energy.startAt, 1)
                    let x = { (t: Double) in w * CGFloat(min(max((t - energy.startAt) / span, 0), 1)) }
                    let pts = energy.curve.map { CGPoint(x: x($0.t), y: y($0.v)) }
                    Path { p in
                        p.addLines(pts)
                        p.addLine(to: CGPoint(x: pts.last!.x, y: y(0)))
                        p.addLine(to: CGPoint(x: pts.first!.x, y: y(0)))
                        p.closeSubpath()
                    }
                    .fill(Palette.band(last.v).opacity(0.1))
                    ForEach(Array(zip(energy.curve, energy.curve.dropFirst()).enumerated()), id: \.offset) { _, seg in
                        Path { p in
                            p.move(to: CGPoint(x: x(seg.0.t), y: y(seg.0.v)))
                            p.addLine(to: CGPoint(x: x(seg.1.t), y: y(seg.1.v)))
                        }
                        .stroke(Palette.band(seg.1.v), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    }
                    Path { p in
                        p.move(to: CGPoint(x: x(last.t), y: y(last.v)))
                        p.addLine(to: CGPoint(x: w, y: y(last.v)))
                    }
                    .stroke(Color.white.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
                    Circle()
                        .fill(Palette.band(last.v))
                        .overlay(Circle().stroke(Color(hex: 0x151B1F), lineWidth: 2))
                        .frame(width: 8, height: 8)
                        .position(x: x(last.t), y: y(last.v))
                    ForEach(hourTicks(from: energy.startAt, to: end), id: \.self) { t in
                        Text(Fmt.clock(ms: t, zone: zone, h24: true).prefix(2))
                            .font(Typo.num(11, .medium))
                            .foregroundStyle(Palette.muted)
                            .fixedSize()
                            .position(x: min(x(t) + 7, w - 7), y: geo.size.height - 6)
                    }
                }
            }
        }
    }

    /// Wake, then every five hours while the label still fits.
    private func hourTicks(from start: Double, to end: Double) -> [Double] {
        (0..<5).map { start + Double($0) * 5 * 3_600_000 }.filter { $0 <= end - 3_600_000 }
    }
}

/// Recovery for the last seven days as band-coloured bars. A null day is a gap.
struct WeekBars: View {
    let values: [Double?]

    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(values.enumerated()), id: \.offset) { _, v in
                    RoundedRectangle(cornerRadius: 4)
                        .fill(v == nil ? Color.clear : Palette.band(v))
                        .frame(height: max(4, geo.size.height * CGFloat((v ?? 0) / 100)))
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .widgetAccentable()
                }
            }
        }
    }
}

/// The zortBit mark: two offset pills.
struct Mark: View {
    var size: CGFloat = 14

    var body: some View {
        let u = size / 15
        ZStack(alignment: .topLeading) {
            Capsule().fill(Palette.optimal).frame(width: 4.2 * u, height: 11 * u).offset(x: 2.4 * u, y: 0)
            Capsule().fill(Palette.strainText).frame(width: 4.2 * u, height: 11 * u).offset(x: 8.4 * u, y: 4 * u)
        }
        .frame(width: size, height: size, alignment: .topLeading)
    }
}

/// One status line: an icon and a short sentence.
struct StatusLine: View {
    let status: Status

    var body: some View {
        HStack(spacing: 6) {
            status.icon.view.frame(width: 14, height: 14)
            Text(status.text).font(Typo.text(12, .medium)).lineLimit(1).minimumScaleFactor(0.75)
        }
        .foregroundStyle(status.tint)
    }
}

// MARK: Lock screen

/// Lock circular gauge: a 270 degree arc with round caps, one colour.
struct LockGauge: View {
    let fraction: Double?
    var notch: Double? = nil
    var lineWidth: CGFloat = 5.5

    var body: some View {
        let span = 270.0 / 360.0
        ZStack {
            Circle().inset(by: lineWidth / 2).trim(from: 0, to: span)
                .stroke(Color.white.opacity(0.28), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            if let fraction, fraction > 0 {
                Circle().inset(by: lineWidth / 2).trim(from: 0, to: min(fraction, 1) * span)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .widgetAccentable()
            }
            if let notch {
                Circle().inset(by: lineWidth / 2).trim(from: notch * span - 0.006, to: notch * span + 0.006)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: lineWidth))
            }
        }
        .rotationEffect(.degrees(135))
        .probed("LockGauge")
    }
}

/// Lock rectangular meter: a thin pill, optional target notch.
struct LockMeter: View {
    let fraction: Double?
    var notch: Double? = nil

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.28))
                if let fraction, fraction > 0 {
                    Capsule().fill(Color.white).frame(width: geo.size.width * min(fraction, 1)).widgetAccentable()
                }
                if let notch {
                    Rectangle().fill(Color.white).frame(width: 1.5).offset(x: geo.size.width * notch)
                }
            }
        }
        .frame(height: 4)
        .probed("LockMeter")
    }
}
