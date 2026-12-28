import ActivityKit
import Foundation

/// The lock screen and Dynamic Island countdown for a goal's last 8 hours.
@MainActor
enum LiveCountdowns {
    private static var running: Task<Void, Never>?

    static func sync(_ goals: [Goal]) {
        let previous = running
        running = Task { await previous?.value; await apply(goals) }
    }

    private static func apply(_ goals: [Goal]) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let now = Date.now
        var covered: Set<UUID> = []
        for activity in Activity<CountdownAttributes>.activities {
            guard activity.activityState != .ended, activity.activityState != .dismissed else { continue }
            let id = activity.attributes.goalID
            guard let g = goals.first(where: { $0.id == id }), g.isTicking(now), g.end == activity.attributes.end, !covered.contains(id) else {
                await activity.end(nil, dismissalPolicy: .immediate)
                continue
            }
            covered.insert(id)
            if activity.content.state != state(g) { await activity.update(content(g)) }
        }
        for g in goals where g.isTicking(now) && !covered.contains(g.id) {
            let attributes = CountdownAttributes(goalID: g.id, end: g.end)
            if g.left(now) <= CountdownAttributes.window {
                _ = try? Activity.request(attributes: attributes, content: content(g))
            } else if #available(iOS 26.0, *) {
                // Older versions of iOS can only start it while the app is open.
                _ = try? Activity.request(
                    attributes: attributes, content: content(g), style: .standard,
                    alertConfiguration: AlertConfiguration(title: "\(g.name)", body: "The last 8 hours have started.", sound: .default),
                    start: g.end.addingTimeInterval(-CountdownAttributes.window))
            }
        }
    }

    private static func state(_ g: Goal) -> CountdownAttributes.ContentState {
        .init(name: g.name, nextWire: g.nextWire?.text)
    }
    private static func content(_ g: Goal) -> ActivityContent<CountdownAttributes.ContentState> {
        ActivityContent(state: state(g), staleDate: g.end)
    }
}
