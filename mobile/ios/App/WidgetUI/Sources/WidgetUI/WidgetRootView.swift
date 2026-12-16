import SwiftUI
import WidgetModel

public struct WidgetRootView: View {
    let kind: WidgetKind
    let snapshot: WidgetSnapshot

    public init(kind: WidgetKind, snapshot: WidgetSnapshot) {
        self.kind = kind
        self.snapshot = snapshot
    }

    public var body: some View {
        Text("\(kind.rawValue) · \(snapshot.link.rawValue)")
            .containerBackground(.black, for: .widget)
    }
}
