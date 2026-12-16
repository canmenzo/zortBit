import SwiftUI
import XCTest
@testable import WidgetModel
@testable import WidgetUI

@MainActor
final class PrimitiveSnapshotTests: XCTestCase {
    private let levels: [(String, Double?)] = [("0", 0), ("50", 0.5), ("100", 1), ("null", nil)]

    private func row(_ title: String, _ cell: @escaping (Double?) -> AnyView) -> AnyView {
        AnyView(HStack(spacing: 16) {
            Text(title).font(.caption).foregroundStyle(.white).frame(width: 70, alignment: .leading)
            ForEach(levels, id: \.0) { level in cell(level.1).frame(width: 110, height: 110) }
        })
    }

    func testPrimitiveSheet() {
        let target = WidgetSummary.Target(low: 10.2, high: 13.2)
        let energy = Samples.canonical.energy.value
        let pct = { (f: Double?) in f.map { $0 * 100 } }
        let rows: [AnyView] = [
            row("ring") { f in AnyView(ZStack {
                ScoreRing(fraction: f, color: Palette.band(pct(f))).frame(width: 88, height: 88)
                NumberText(text: Fmt.percent(pct(f)), unit: "%", size: 28)
            }) },
            row("strain") { f in AnyView(ZStack {
                StrainRing(value: f.map { $0 * 21 }, target: target).frame(width: 88, height: 88)
                NumberText(text: Fmt.one(f.map { $0 * 21 }), size: 28)
            }) },
            row("dashed") { f in AnyView(DashedBar(fraction: f, color: Palette.band(pct(f)))) },
            row("stress") { f in AnyView(ZStack {
                StressGauge(value: f.map { $0 * 3 })
                NumberText(text: Fmt.one(f.map { $0 * 3 }), size: 30)
            }) },
            row("week") { f in AnyView(WeekBars(values: [pct(f), 81, 30, nil, 90, 71, pct(f)])) },
            row("curve") { f in AnyView(EnergyCurve(energy: f == nil ? nil : energy, end: 1797336600000 + 16 * 3_600_000, zone: "America/New_York")) },
            row("lock") { f in AnyView(ZStack {
                Circle().fill(Color.white.opacity(0.14))
                LockGauge(fraction: f, notch: 0.56).padding(5)
                NumberText(text: Fmt.percent(pct(f)), size: 27)
            }) },
            row("meter") { f in AnyView(LockMeter(fraction: f, notch: 0.56)) },
            AnyView(HStack(spacing: 16) {
                Mark()
                StatusLine(icon: Image(systemName: "arrow.triangle.2.circlepath"), text: "Dün gecenin uykusu bekleniyor")
                StatusLine(icon: Image(systemName: "exclamationmark.triangle"), text: "Sunucuya ulaşılamadı", tint: Palette.warning, bold: true)
            }),
        ]
        let sheet = VStack(alignment: .leading, spacing: 14) {
            ForEach(rows.indices, id: \.self) { rows[$0] }
        }
        .padding(20)
        .background(Palette.background)
        _ = snapshot(sheet, size: CGSize(width: 620, height: 1120), name: "B2-primitives")
    }
}
