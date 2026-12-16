import SwiftUI
import WidgetKit

/// Colours from the canvases and the dark tokens in src/app/globals.css.
enum Palette {
    static let recoveryGreen = Color(hex: 0x16EC06)
    static let recoveryYellow = Color(hex: 0xFFDE00)
    static let recoveryRed = Color(hex: 0xFF0026)
    static let strain = Color(hex: 0x0093E7)
    static let strainText = Color(hex: 0x1FA0F0)
    static let sleep = Color(hex: 0x7BA1BB)
    static let sleepDeep = Color(hex: 0x39597B)
    static let optimal = Color(hex: 0x00F19F)
    static let warning = Color(hex: 0xFFA722)
    static let stressLow = Color(hex: 0x67AEE6)
    static let stressMedium = optimal
    static let stressHigh = warning

    static let track = Color(hex: 0x33383C)
    /// In accented (tinted) and vibrant modes the system recolours everything, so the dark track would vanish.
    static func track(_ mode: WidgetRenderingMode) -> Color { mode == .fullColor ? track : Color.white.opacity(0.25) }
    static let target = Color(hex: 0x5A5E61)
    static let chip = Color(hex: 0x3B4244)
    static let tile = Color(hex: 0x232629)
    static let text = Color.white
    static let secondary = Color(hex: 0xBABAC0)
    static let muted = Color(hex: 0xA9AEB3)
    static let hairline = Color.white.opacity(0.1)
    static let background = LinearGradient(
        stops: [
            .init(color: Color(hex: 0x1D2529), location: 0),
            .init(color: Color(hex: 0x151B1F), location: 0.55),
            .init(color: Color(hex: 0x101518), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )

    /// Recovery and Energy Bank band: 67 and up green, 34 to 66 yellow, below 34 red (src/lib/bands.ts).
    static func band(_ value: Double?) -> Color {
        guard let value else { return track }
        if value >= 67 { return recoveryGreen }
        if value >= 34 { return recoveryYellow }
        return recoveryRed
    }

    static func stress(_ level: String?) -> Color {
        switch level {
        case "low": stressLow
        case "medium": stressMedium
        case "high": stressHigh
        default: muted
        }
    }
}

enum Typo {
    /// Numerals: system bold, condensed, tabular. Stands in for the app's Barlow.
    static func num(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight).width(.condensed).monospacedDigit()
    }

    static func text(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
