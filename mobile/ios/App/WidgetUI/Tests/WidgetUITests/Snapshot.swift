import SwiftUI
import XCTest

/// Renders a view with ImageRenderer and writes `<name>.png` into $SNAPSHOT_DIR when it is set.
@MainActor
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
