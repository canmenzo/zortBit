import Foundation
import WidgetModel

public enum TimelinePlan {
    /// The app's own staleness threshold (STALE_MS in src/server/queries/settings.ts).
    static let staleAfter: TimeInterval = 2 * 3600

    /// Entries change only the link state, never a number: now, then the moments the data turns stale (two hours after
    /// the fetch, and the next local midnight in the summary's zone). The server changes at most every 15 minutes.
    public static func make(_ s: WidgetSnapshot, now: Date) -> (entries: [(Date, WidgetSnapshot)], reloadAfter: Date) {
        var dates = [now]
        if s.link == .ok, let summary = s.summary, let fetched = s.fetchedAt {
            dates.append(fetched.addingTimeInterval(staleAfter))
            let cal = calendar(summary.timeZone)
            if let midnight = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) { dates.append(midnight) }
        }
        let entries = Set(dates.filter { $0 >= now }).sorted().map { ($0, at(s, $0)) }
        return (entries, now.addingTimeInterval(reloadMinutes(s, now: now) * 60))
    }

    /// The snapshot as it reads at `date`: a fetched summary turns stale after two hours or once its day is over.
    static func at(_ s: WidgetSnapshot, _ date: Date) -> WidgetSnapshot {
        guard s.link == .ok, let summary = s.summary, let fetched = s.fetchedAt else { return s }
        let old = date.timeIntervalSince(fetched) >= staleAfter || localDay(date, summary.timeZone) != summary.day
        return old ? WidgetSnapshot(link: .stale, summary: summary, fetchedAt: fetched) : s
    }

    /// 15 minutes after a failed request and while the night is awaited (05:00 to 11:00), an hour overnight, else 30.
    static func reloadMinutes(_ s: WidgetSnapshot, now: Date) -> Double {
        if s.link == .unreachable { return 15 }
        let hour = calendar(s.summary?.timeZone).component(.hour, from: now)
        if hour < 5 { return 60 }
        if hour < 11, s.summary?.dialsReason?.reason == .awaiting_sleep_sync { return 15 }
        return 30
    }

    static func calendar(_ zone: String?) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone.flatMap(TimeZone.init(identifier:)) ?? .current
        return cal
    }

    static func localDay(_ date: Date, _ zone: String) -> String {
        let c = calendar(zone).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
