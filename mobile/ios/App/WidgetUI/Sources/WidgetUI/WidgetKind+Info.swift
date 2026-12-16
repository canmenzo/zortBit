import WidgetKit
import WidgetModel

public extension WidgetKind {
    var families: [WidgetFamily] {
        switch self {
        case .recovery: [.systemSmall, .systemMedium, .accessoryCircular]
        case .strain: [.systemSmall, .accessoryCircular]
        case .energy: [.systemSmall, .systemMedium, .accessoryCircular]
        case .sleep: [.systemSmall]
        case .stress: [.systemSmall]
        case .planner: [.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline]
        case .today: [.systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline]
        case .pulseAge: [.accessoryRectangular]
        }
    }

    var displayName: String { Copy.kindName(self) }
    var blurb: String { Copy.kindBlurb(self) }
}
