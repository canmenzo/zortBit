import Foundation

/// Fixed summaries for previews, placeholders and tests. `canonicalJSON` is byte for byte
/// `Tests/WidgetModelTests/Fixtures/summary.json` (plan section 1.5), minus the final newline.
public enum Samples {
    public static let canonicalJSON = #"""
{
  "v": 1,
  "generatedAt": 1797363300000,
  "day": "2026-12-15",
  "timeZone": "America/New_York",
  "timeFormat": "24",
  "sync": { "lastSuccessAt": 1797363300000, "state": "ok", "connection": "connected" },
  "dialsReason": null,
  "recovery": { "value": 72, "reason": null, "provisional": false },
  "hrv": { "value": 64, "reason": null, "provisional": false },
  "rhr": { "value": 52, "reason": null, "provisional": false },
  "recoveryWeek": [
    { "day": "2026-12-09", "value": 62 }, { "day": "2026-12-10", "value": 81 }, { "day": "2026-12-11", "value": 30 },
    { "day": "2026-12-12", "value": null }, { "day": "2026-12-13", "value": 90 }, { "day": "2026-12-14", "value": 71 },
    { "day": "2026-12-15", "value": 72 }
  ],
  "sleep": { "value": 86, "reason": null, "provisional": false },
  "asleepMin": { "value": 444, "reason": null, "provisional": false },
  "strain": { "value": 9.4, "reason": null, "provisional": false },
  "strainTarget": { "low": 10.2, "high": 13.2 },
  "energy": {
    "value": {
      "current": 64, "startLevel": 88, "startAt": 1797336600000, "charged": 4, "drained": -28,
      "curve": [ { "t": 1797336600000, "v": 88 }, { "t": 1797350100000, "v": 71 }, { "t": 1797363300000, "v": 64 } ]
    },
    "reason": null, "provisional": false
  },
  "stress": { "value": { "value": 1.3, "level": "medium", "at": 1797363300000, "dayAverage": false }, "reason": null, "provisional": false },
  "monitor": { "value": { "inRange": 5, "total": 5, "flagged": 0 }, "reason": null, "provisional": false },
  "planner": {
    "value": {
      "needMin": 475, "wakeAt": 1797423000000,
      "plans": [
        { "key": "peak", "share": 1, "sleepMin": 475, "bedtimeAt": 1797394500000 },
        { "key": "perform", "share": 0.85, "sleepMin": 404, "bedtimeAt": 1797398760000 },
        { "key": "get_by", "share": 0.7, "sleepMin": 333, "bedtimeAt": 1797403020000 }
      ]
    },
    "reason": null, "provisional": false
  },
  "pulseAge": { "value": { "pulseAge": 24.1, "deltaYears": -2.9 }, "reason": null, "provisional": false }
}
"""#

    public static let canonical = decode(canonicalJSON)

    /// Morning before last night lands (States board "Waiting for sleep").
    public static let awaiting = patched([
        "dialsReason": ["reason": "awaiting_sleep_sync"],
        "recovery": missing("awaiting_sleep_sync"),
        "hrv": missing("awaiting_sleep_sync"),
        "rhr": missing("awaiting_sleep_sync"),
        "sleep": missing("awaiting_sleep_sync"),
        "asleepMin": missing("awaiting_sleep_sync"),
        "strain": present(0.8),
        "energy": missing("awaiting_sleep_sync"),
        "planner": missing("awaiting_sleep_sync"),
    ])

    /// First nights: Recovery has no baseline yet (States board "Kalibrasyon").
    public static let calibrating = patched([
        "dialsReason": ["reason": "calibrating", "nightsLeft": 3],
        "recovery": missing("calibrating", nightsLeft: 3),
        "hrv": missing("calibrating", nightsLeft: 3),
        "rhr": missing("calibrating", nightsLeft: 3),
        "sleep": present(81),
        "strain": present(6.2),
        "pulseAge": missing("calibrating", nightsLeft: 3),
    ])

    /// Every metric missing with `no_data`, as for a fresh profile.
    public static let empty = patched([
        "dialsReason": ["reason": "no_data"],
        "recovery": missing("no_data"), "hrv": missing("no_data"), "rhr": missing("no_data"),
        "recoveryWeek": (0..<7).map { ["day": "2026-12-\(String(format: "%02d", 9 + $0))", "value": NSNull()] },
        "sleep": missing("no_data"), "asleepMin": missing("no_data"), "strain": missing("no_data"),
        "strainTarget": NSNull(),
        "energy": missing("no_data"), "stress": missing("no_data"), "monitor": missing("no_data"),
        "planner": missing("no_data"), "pulseAge": missing("no_data"),
    ])

    /// Canonical values with Recovery, Sleep and Strain still provisional.
    public static let provisional = patched([
        "recovery": present(72, provisional: true),
        "sleep": present(86, provisional: true),
        "strain": present(9.4, provisional: true),
    ])

    /// The four States boards plus provisional, as snapshots a view receives.
    public enum Snapshots {
        static let fetched = Date(timeIntervalSince1970: 1797363300)
        public static let normal = WidgetSnapshot(link: .ok, summary: canonical, fetchedAt: fetched)
        public static let awaiting = WidgetSnapshot(link: .ok, summary: Samples.awaiting, fetchedAt: fetched)
        public static let calibrating = WidgetSnapshot(link: .ok, summary: Samples.calibrating, fetchedAt: fetched)
        public static let stale = WidgetSnapshot(link: .stale, summary: canonical, fetchedAt: fetched)
        public static let unreachable = WidgetSnapshot(link: .unreachable, summary: canonical, fetchedAt: fetched)
        public static let unreachableNoCache = WidgetSnapshot(link: .unreachable, summary: nil, fetchedAt: nil)
        public static let signedOut = WidgetSnapshot(link: .signedOut, summary: nil, fetchedAt: nil)
        public static let provisional = WidgetSnapshot(link: .ok, summary: Samples.provisional, fetchedAt: fetched)
        public static let empty = WidgetSnapshot(link: .ok, summary: Samples.empty, fetchedAt: fetched)
    }

    private static func missing(_ reason: String, nightsLeft: Int? = nil) -> [String: Any] {
        var m: [String: Any] = ["value": NSNull(), "reason": reason, "provisional": false]
        if let nightsLeft { m["nightsLeft"] = nightsLeft }
        return m
    }

    private static func present(_ value: Double, provisional: Bool = false) -> [String: Any] {
        ["value": value, "reason": NSNull(), "provisional": provisional]
    }

    private static func patched(_ edits: [String: Any]) -> WidgetSummary {
        var root = try! JSONSerialization.jsonObject(with: Data(canonicalJSON.utf8)) as! [String: Any]
        root.merge(edits) { _, new in new }
        return try! JSONDecoder().decode(WidgetSummary.self, from: JSONSerialization.data(withJSONObject: root))
    }

    private static func decode(_ json: String) -> WidgetSummary {
        try! JSONDecoder().decode(WidgetSummary.self, from: Data(json.utf8))
    }
}
