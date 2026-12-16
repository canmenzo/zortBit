import Foundation

public enum ReasonCode: String, Codable, Sendable, CaseIterable {
    case calibrating, no_hrv_last_night, awaiting_sleep_sync, insufficient_hr_data, band_not_worn, no_data
    // Mirrors normalizeReason in src/lib/reasons.ts: an unknown code is no_data.
    public init(from decoder: Decoder) throws {
        self = ReasonCode(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .no_data
    }
}

public struct Metric<T: Codable & Sendable>: Codable, Sendable {
    public let value: T?
    public let reason: ReasonCode?
    public let provisional: Bool
    public let nightsLeft: Int?

    public init(value: T?, reason: ReasonCode?, provisional: Bool, nightsLeft: Int? = nil) {
        self.value = value
        self.reason = reason
        self.provisional = provisional
        self.nightsLeft = nightsLeft
    }
}

public struct WidgetSummary: Codable, Sendable {
    public struct Sync: Codable, Sendable { public let lastSuccessAt: Double?; public let state: String; public let connection: String }
    public struct DialsReason: Codable, Sendable { public let reason: ReasonCode; public let nightsLeft: Int? }
    public struct DayValue: Codable, Sendable { public let day: String; public let value: Double? }
    public struct Target: Codable, Sendable { public let low: Double; public let high: Double }
    public struct Point: Codable, Sendable { public let t: Double; public let v: Double }
    public struct Energy: Codable, Sendable {
        public let current: Double, startLevel: Double, startAt: Double, charged: Double, drained: Double
        public let curve: [Point]
    }
    public struct Stress: Codable, Sendable { public let value: Double; public let level: String; public let at: Double?; public let dayAverage: Bool }
    public struct Monitor: Codable, Sendable { public let inRange: Int, total: Int, flagged: Int }
    public struct Plan: Codable, Sendable { public let key: String; public let share: Double, sleepMin: Double, bedtimeAt: Double }
    public struct Planner: Codable, Sendable { public let needMin: Double, wakeAt: Double; public let plans: [Plan] }
    public struct PulseAge: Codable, Sendable { public let pulseAge: Double, deltaYears: Double }

    public let v: Int
    public let generatedAt: Double
    public let day: String
    public let timeZone: String
    public let timeFormat: String
    public let sync: Sync
    public let dialsReason: DialsReason?
    public let recovery: Metric<Double>
    public let hrv: Metric<Double>
    public let rhr: Metric<Double>
    public let recoveryWeek: [DayValue]
    public let sleep: Metric<Double>
    public let asleepMin: Metric<Double>
    public let strain: Metric<Double>
    public let strainTarget: Target?
    public let energy: Metric<Energy>
    public let stress: Metric<Stress>
    public let monitor: Metric<Monitor>
    public let planner: Metric<Planner>
    public let pulseAge: Metric<PulseAge>
}
