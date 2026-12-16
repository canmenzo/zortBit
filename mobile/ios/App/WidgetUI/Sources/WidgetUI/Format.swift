import Foundation

/// Every number a view shows goes through here. A nil value is always "--".
enum Fmt {
    static let dash = "--"

    /// 72.4 -> "72". The "%" is drawn by the view.
    static func percent(_ v: Double?) -> String {
        guard let v else { return dash }
        return String(Int(v.rounded()))
    }

    /// One decimal: Strain, stress, Pulse Age.
    static func one(_ v: Double?) -> String {
        guard let v else { return dash }
        return String(format: "%.1f", v)
    }

    /// Minutes as h:mm, 444 -> "7:24".
    static func hm(minutes: Double?) -> String {
        guard let minutes else { return dash }
        let m = Int(minutes.rounded())
        return String(format: "%d:%02d", m / 60, m % 60)
    }

    /// Energy Bank deltas with a typographic minus: "+4", "−28".
    static func signed(_ v: Double?) -> String {
        guard let v else { return dash }
        let n = Int(v.rounded())
        return n < 0 ? "\u{2212}\(-n)" : "+\(n)"
    }

    /// An epoch-ms instant as a clock time in the summary's zone, never the device's.
    static func clock(ms: Double?, zone: String, h24: Bool) -> String {
        guard let ms else { return dash }
        return clock(Date(timeIntervalSince1970: ms / 1000), zone: zone, h24: h24)
    }

    static func clock(_ date: Date?, zone: String, h24: Bool) -> String {
        guard let date else { return dash }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: zone) ?? .current
        f.dateFormat = h24 ? "HH:mm" : "h:mm a"
        return f.string(from: date)
    }

    /// "Sal 15 Ara" for a YYYY-MM-DD day.
    static func day(_ day: String?) -> String {
        guard let day else { return dash }
        let parse = DateFormatter()
        parse.locale = Locale(identifier: "en_US_POSIX")
        parse.timeZone = TimeZone(identifier: "UTC")
        parse.dateFormat = "yyyy-MM-dd"
        guard let date = parse.date(from: day) else { return dash }
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "EEE d MMM"
        return f.string(from: date)
    }
}
