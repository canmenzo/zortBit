import SwiftUI
import WidgetModel

/// What every view reads: the summary when one may be shown, and the whole-widget state.
struct Model {
    let link: LinkState
    /// nil when signed out or when nothing was ever fetched.
    let s: WidgetSummary?
    let fetchedAt: Date?

    init(_ snapshot: WidgetSnapshot) {
        link = snapshot.link
        s = snapshot.link == .signedOut ? nil : snapshot.summary
        fetchedAt = snapshot.fetchedAt
    }

    /// Last values stay on screen but faded when they may be out of date.
    var dimmed: Bool { link == .stale || link == .unreachable }
    var zone: String { s?.timeZone ?? TimeZone.current.identifier }
    var h24: Bool { s?.timeFormat != "12" }

    func clock(ms: Double?) -> String { Fmt.clock(ms: ms, zone: zone, h24: h24) }
    func clock(_ date: Date?) -> String { Fmt.clock(date, zone: zone, h24: h24) }

    var peak: WidgetSummary.Plan? { s?.planner.value?.plans.first }

    /// The one status a widget shows, most important first. `metric` is the widget's own reason, if any.
    func status(metric: (ReasonCode, Int?)? = nil, short: Bool = false) -> Status? {
        switch link {
        case .signedOut: return Status(icon: .mark, text: Copy.link(.signedOut)!, trailing: Copy.tapToConnect)
        case .unreachable: return Status(icon: .warning, text: Copy.link(.unreachable)!, trailing: fetchedAt.map { Copy.lastData(clock($0)) }, tint: Palette.warning)
        case .stale: return Status(icon: .clock, text: Copy.lastData(clock(fetchedAt)))
        case .ok: break
        }
        if s?.sync.connection == "auth_revoked" {
            return Status(icon: .warning, text: Copy.authRevoked, trailing: synced, tint: Palette.warning)
        }
        if let metric, let text = short ? Copy.reasonShort(metric.0, nightsLeft: metric.1) : Copy.reason(metric.0, nightsLeft: metric.1) {
            return Status(icon: .reason(metric.0), text: text, trailing: synced)
        }
        return nil
    }

    var synced: String? { s.map { _ in Copy.synced(clock(ms: s?.sync.lastSuccessAt)) } }
    var syncStale: Bool { s?.sync.state == "stale" }

    /// Home's one reason line for multi-metric widgets.
    var dialsReason: (ReasonCode, Int?)? { s?.dialsReason.map { ($0.reason, $0.nightsLeft) } }
}

struct Status {
    enum Icon {
        case mark, warning, clock, reason(ReasonCode)

        @ViewBuilder var view: some View {
            switch self {
            case .mark: Mark()
            case .warning: Image(systemName: "exclamationmark.triangle").resizable().scaledToFit()
            case .clock: Image(systemName: "clock").resizable().scaledToFit()
            case .reason(let code):
                Image(systemName: code == .calibrating ? "hourglass" : code == .awaiting_sleep_sync ? "arrow.triangle.2.circlepath" : "info.circle")
                    .resizable().scaledToFit()
            }
        }
    }

    let icon: Icon
    let text: String
    var trailing: String? = nil
    var tint: Color = Palette.secondary
}

/// A metric's reason, when it has no value.
func missing<T>(_ m: WidgetModel.Metric<T>?) -> (ReasonCode, Int?)? {
    guard let m, m.value == nil, let r = m.reason else { return nil }
    return (r, m.nightsLeft)
}

/// Every place a widget can open. Views link only through this, so a test can check it against DeepLink.paths.
enum Dest: String, CaseIterable {
    case home = "/"
    case recovery = "/recovery"
    case strain = "/strain"
    case sleep = "/sleep"
    case stress = "/health/stress"
    case monitor = "/health/monitor"
    case healthspan = "/health/healthspan"

    static func of(_ kind: WidgetKind) -> Dest {
        switch kind {
        case .recovery: .recovery
        case .strain: .strain
        case .energy, .today: .home
        case .sleep, .planner: .sleep
        case .stress: .stress
        case .pulseAge: .healthspan
        }
    }
}

extension Model {
    /// The signed-out state always opens Home, where the app asks to sign in.
    func url(_ dest: Dest) -> URL { DeepLink.url(link == .signedOut ? Dest.home.rawValue : dest.rawValue) }
}
