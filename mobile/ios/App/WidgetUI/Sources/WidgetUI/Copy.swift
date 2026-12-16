import WidgetModel

/// Every user-facing string the widgets show.
public enum Copy {
    static func kindName(_ kind: WidgetKind) -> String {
        switch kind {
        case .recovery: "Recovery"
        case .strain: "Strain"
        case .energy: "Energy Bank"
        case .sleep: "Uyku"
        case .stress: "Stres"
        case .planner: "Uyku planı"
        case .today: "Günün özeti"
        case .pulseAge: "Pulse Age"
        }
    }

    static func kindBlurb(_ kind: WidgetKind) -> String {
        switch kind {
        case .recovery: "Bugünkü Recovery, HRV ve dinlenik nabız."
        case .strain: "Günün Strain değeri ve hedefi."
        case .energy: "Energy Bank seviyesi ve günün eğrisi."
        case .sleep: "Dün geceki uyku ve bu geceki yatış saati."
        case .stress: "Anlık stres seviyesi."
        case .planner: "Bu gece için önerilen yatış saati."
        case .today: "Sleep, Recovery ve Strain bir arada."
        case .pulseAge: "Pulse Age ve gerçek yaşınla farkı."
        }
    }
}
