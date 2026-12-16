import WidgetModel

/// Every user-facing string the widgets show. Values arrive already formatted, so "--" passes through.
public enum Copy {
    static func kindName(_ kind: WidgetKind) -> String {
        switch kind {
        case .recovery: "Recovery"
        case .strain: "Strain"
        case .energy: "Energy Bank"
        case .sleep: "Sleep"
        case .stress: "Stress"
        case .planner: "Sleep Planner"
        case .today: "Today"
        case .pulseAge: "Pulse Age"
        }
    }

    static func kindBlurb(_ kind: WidgetKind) -> String {
        switch kind {
        case .recovery: "Today's Recovery, HRV and resting heart rate."
        case .strain: "Today's Strain and your target."
        case .energy: "Energy Bank level and today's curve."
        case .sleep: "Last night's sleep and tonight's bedtime."
        case .stress: "Your current stress level."
        case .planner: "Suggested bedtime for tonight."
        case .today: "Sleep, Recovery and Strain together."
        case .pulseAge: "Pulse Age and how it compares to your age."
        }
    }

    /// A missing metric's status line. `no_data` has none.
    static func reason(_ code: ReasonCode, nightsLeft: Int?) -> String? {
        switch code {
        case .awaiting_sleep_sync: "Waiting for last night's sleep"
        case .calibrating: nightsLeft.map { "Calibrating: \($0) \($0 == 1 ? "night" : "nights") left" } ?? "Calibrating"
        case .no_hrv_last_night: "No HRV last night"
        case .insufficient_hr_data: "Not enough heart rate data"
        case .band_not_worn: "Band not worn"
        case .no_data: nil
        }
    }

    /// The same line where a small widget has room for only a few words.
    static func reasonShort(_ code: ReasonCode, nightsLeft: Int?) -> String? {
        code == .awaiting_sleep_sync ? "Waiting for sleep" : reason(code, nightsLeft: nightsLeft)
    }

    /// "72%", but a missing value stays "--" with no unit.
    static func pct(_ s: String) -> String { s == Fmt.dash ? s : "\(s)%" }

    /// The whole-widget line for a link state other than `ok`.
    static func link(_ state: LinkState) -> String? {
        switch state {
        case .ok: nil
        case .stale: "Data is out of date"
        case .unreachable: "Can't reach the server"
        case .signedOut: "Not signed in"
        }
    }

    static let tapToConnect = "Tap to connect"
    static let authRevoked = "Google disconnected"
    static let provisional = "provisional"
    static func synced(_ time: String) -> String { "Synced \(time)" }
    static func lastData(_ time: String) -> String { "Last data \(time)" }

    enum Label {
        static let recovery = "RECOVERY"
        static let strain = "STRAIN"
        static let sleep = "SLEEP"
        static let energy = "ENERGY BANK"
        static let stress = "STRESS MONITOR"
        static let planner = "SLEEP PLANNER"
        static let monitor = "HEALTH MONITOR"
        static let pulseAge = "PULSE AGE"
        static let week = "LAST 7 DAYS"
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
        if recovery >= 67 { return "Ready to go" }
        if recovery >= 34 { return "Steady day" }
        return "Time to recover"
    }

    static func stressLevel(_ level: String?) -> String {
        switch level {
        case "low": "Low"
        case "medium": "Medium"
        case "high": "High"
        default: "--"
        }
    }

    static func strainTarget(high: String, left: String) -> String { "Target \(high) · \(left) left" }
    static func strainTargetOnly(_ high: String) -> String { "Target \(high)" }
    static let strainInRange = "On target"
    static func strainOver(high: String) -> String { "Target \(high) · over" }

    static func energyStart(_ percent: String, _ time: String) -> String { "Started \(pct(percent)) · \(time)" }
    static let charged = "Charged"
    static let drained = "Drained"

    static func sleepPerformance(_ percent: String) -> String { "Performance \(pct(percent))" }
    static func bedtimeTonight(_ time: String) -> String { "Bedtime tonight \(time)" }

    static func stressUpdated(_ time: String) -> String { "Updated \(time)" }
    static let stressDayAverage = "Day average"

    static let suggestedBedtime = "Suggested bedtime"
    static let usualWake = "Usual wake"
    static let sleepNeed = "Sleep need"
    static let bedtime = "Bedtime"
    static let wake = "Wake"
    static func need(_ hm: String) -> String { "need \(hm)" }
    static func plan(_ key: String?) -> String {
        switch key {
        case "peak": "Peak"
        case "perform": "Perform"
        case "get_by": "Get by"
        default: "--"
        }
    }

    static let monitorInRange = "In range"
    static func monitorOut(_ flagged: Int) -> String { "\(flagged) out of range" }
    static func monitorCount(_ inRange: String, _ total: String) -> String { "\(inRange)/\(total) metrics" }

    static func lockPlannerWake(_ wake: String, _ sleep: String) -> String { "Wake \(wake) · \(sleep) sleep" }
    static func inlinePlanner(_ time: String) -> String { "Bedtime \(time)" }
    static func inlineToday(recovery: String, strain: String) -> String { "Recovery \(pct(recovery)) · Strain \(strain)" }

    static func pulseAgeDelta(_ years: Double?) -> String {
        guard let years else { return "--" }
        return "\(Fmt.one(abs(years))) years \(years <= 0 ? "younger" : "older")"
    }
}
