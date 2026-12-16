import WidgetModel

/// Every user-facing string the widgets show. Values arrive already formatted, so "--" passes through.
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

    /// A missing metric's status line. `no_data` has none.
    static func reason(_ code: ReasonCode, nightsLeft: Int?) -> String? {
        switch code {
        case .awaiting_sleep_sync: "Dün gecenin uykusu bekleniyor"
        case .calibrating: nightsLeft.map { "Kalibrasyon: \($0) gece kaldı" } ?? "Kalibrasyon"
        case .no_hrv_last_night: "Dün gece HRV yok"
        case .insufficient_hr_data: "Yeterli nabız verisi yok"
        case .band_not_worn: "Bant takılı değil"
        case .no_data: nil
        }
    }

    /// The same line where a small widget has room for only a few words.
    static func reasonShort(_ code: ReasonCode, nightsLeft: Int?) -> String? {
        code == .awaiting_sleep_sync ? "Uyku bekleniyor" : reason(code, nightsLeft: nightsLeft)
    }

    /// "72%", but a missing value stays "--" with no unit.
    static func pct(_ s: String) -> String { s == Fmt.dash ? s : "\(s)%" }

    /// The whole-widget line for a link state other than `ok`.
    static func link(_ state: LinkState) -> String? {
        switch state {
        case .ok: nil
        case .stale: "Veri eski"
        case .unreachable: "Sunucuya ulaşılamadı"
        case .signedOut: "Oturum açılmamış"
        }
    }

    static let tapToConnect = "Bağlanmak için dokun"
    static let authRevoked = "Google bağlantısı koptu"
    static let provisional = "geçici"
    static func synced(_ time: String) -> String { "Eşitlendi \(time)" }
    static func lastData(_ time: String) -> String { "Son veri \(time)" }

    enum Label {
        static let recovery = "RECOVERY"
        static let strain = "STRAIN"
        static let sleep = "SLEEP"
        static let energy = "ENERGY BANK"
        static let stress = "STRESS MONITOR"
        static let planner = "SLEEP PLANNER"
        static let monitor = "HEALTH MONITOR"
        static let pulseAge = "PULSE AGE"
        static let week = "SON 7 GÜN"
    }

    enum Metric {
        static let recovery = "Recovery"
        static let strain = "Strain"
        static let sleep = "Sleep"
        static let hrv = "HRV"
        static let rhr = "RHR"
    }

    /// Recovery band sentence for the medium widget.
    static func band(_ recovery: Double?) -> String? {
        guard let recovery else { return nil }
        if recovery >= 67 { return "Hazırsın" }
        if recovery >= 34 { return "Dengeli gün" }
        return "Toparlanma zamanı"
    }

    static func stressLevel(_ level: String?) -> String {
        switch level {
        case "low": "Düşük"
        case "medium": "Orta"
        case "high": "Yüksek"
        default: "--"
        }
    }

    static func strainTarget(high: String, left: String) -> String { "Hedef \(high) · \(left) kaldı" }
    static func strainTargetOnly(_ high: String) -> String { "Hedef \(high)" }
    static let strainInRange = "Hedefte"
    static func strainOver(high: String) -> String { "Hedef \(high) · aşıldı" }

    static func energyStart(_ percent: String, _ time: String) -> String { "Başlangıç \(pct(percent)) · \(time)" }
    static let charged = "Dolan"
    static let drained = "Harcanan"

    static func sleepPerformance(_ percent: String) -> String { "Performans \(pct(percent))" }
    static func bedtimeTonight(_ time: String) -> String { "Bu gece yatış \(time)" }

    static func stressUpdated(_ time: String) -> String { "Son güncelleme \(time)" }
    static let stressDayAverage = "Gün ortalaması"

    static let suggestedBedtime = "Önerilen yatış"
    static let usualWake = "Olağan uyanış"
    static let sleepNeed = "Uyku ihtiyacı"
    static let bedtime = "Yatış"
    static let wake = "Kalkış"
    static func need(_ hm: String) -> String { "ihtiyaç \(hm)" }
    static func plan(_ key: String?) -> String {
        switch key {
        case "peak": "Peak"
        case "perform": "Perform"
        case "get_by": "Get by"
        default: "--"
        }
    }

    static let monitorInRange = "Aralık içinde"
    static func monitorOut(_ flagged: Int) -> String { "\(flagged) aralık dışı" }
    static func monitorCount(_ inRange: String, _ total: String) -> String { "\(inRange)/\(total) ölçüm" }

    static func lockPlannerWake(_ wake: String, _ sleep: String) -> String { "Uyanış \(wake) · \(sleep) uyku" }
    static func inlinePlanner(_ time: String) -> String { "Yatış \(time)" }
    static func inlineToday(recovery: String, strain: String) -> String { "Recovery \(pct(recovery)) · Strain \(strain)" }

    static func pulseAgeDelta(_ years: Double?) -> String {
        guard let years else { return "--" }
        return "gerçek yaşından \(Fmt.one(abs(years))) \(years <= 0 ? "genç" : "yaşlı")"
    }
}
