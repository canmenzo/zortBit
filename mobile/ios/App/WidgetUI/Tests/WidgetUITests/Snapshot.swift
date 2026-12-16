import SwiftUI
import WidgetKit
import XCTest
@testable import WidgetModel
@testable import WidgetUI

/// Renders a view with ImageRenderer and writes `<name>.png` into $SNAPSHOT_DIR when it is set.
@MainActor
@discardableResult
func snapshot<V: View>(_ view: V, size: CGSize, name: String, file: StaticString = #filePath, line: UInt = #line) -> CGImage? {
    let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
    renderer.scale = 2
    guard let image = renderer.cgImage else {
        XCTFail("render failed: \(name)", file: file, line: line)
        return nil
    }
    if let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"], let png = UIImage(cgImage: image).pngData() {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }
    return image
}

/// Point sizes of an iPhone 16 class device, and the system's content margin.
func widgetSize(_ family: WidgetFamily) -> CGSize {
    switch family {
    case .systemSmall: CGSize(width: 170, height: 170)
    case .systemMedium: CGSize(width: 364, height: 170)
    case .systemLarge: CGSize(width: 364, height: 382)
    case .accessoryCircular: CGSize(width: 76, height: 76)
    case .accessoryRectangular: CGSize(width: 172, height: 76)
    default: CGSize(width: 260, height: 26)
    }
}

/// A widget as WidgetKit would frame it on the Home Screen: margins, background, corner.
struct Framed: View {
    let kind: WidgetKind
    let family: WidgetFamily
    let snapshot: WidgetSnapshot

    var body: some View {
        let size = widgetSize(family)
        if family == .systemSmall || family == .systemMedium || family == .systemLarge {
            WidgetBody(kind: kind, family: family, snapshot: snapshot)
                .padding(16)
                .frame(width: size.width, height: size.height)
                .background(Palette.background)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        } else {
            WidgetBody(kind: kind, family: family, snapshot: snapshot)
                .frame(width: size.width, height: size.height)
        }
    }
}

let states: [(String, WidgetSnapshot)] = [
    ("normal", Samples.Snapshots.normal),
    ("awaiting", Samples.Snapshots.awaiting),
    ("calibrating", Samples.Snapshots.calibrating),
    ("stale", Samples.Snapshots.stale),
    ("unreachable", Samples.Snapshots.unreachable),
    ("signedOut", Samples.Snapshots.signedOut),
]

/// One sheet per family: a row per kind, a column per state, plus one PNG per widget.
@MainActor
func renderSheet(_ family: WidgetFamily, kinds: [WidgetKind], name: String, backdrop: some View = Color(hex: 0xE9EDF0)) {
    let size = widgetSize(family)
    for kind in kinds {
        for (state, snap) in states {
            snapshot(Framed(kind: kind, family: family, snapshot: snap), size: size, name: "\(name)-\(kind.rawValue)-\(state)")
        }
    }
    let sheet = VStack(alignment: .leading, spacing: 12) {
        ForEach(kinds, id: \.self) { kind in
            HStack(spacing: 12) {
                ForEach(states, id: \.0) { item in Framed(kind: kind, family: family, snapshot: item.1) }
            }
        }
    }
    .padding(12)
    .background(backdrop)
    let cols = CGFloat(states.count), rows = CGFloat(kinds.count)
    snapshot(sheet, size: CGSize(width: cols * (size.width + 12) + 12, height: rows * (size.height + 12) + 12), name: "\(name)-sheet")
}
