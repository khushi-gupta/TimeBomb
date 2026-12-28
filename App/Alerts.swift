import Foundation
import UserNotifications

struct QuietHours: Equatable {
    var isOn = true
    var startMinute = 22 * 60
    var endMinute = 8 * 60

    static var saved: QuietHours {
        let d = UserDefaults.standard
        var q = QuietHours()
        if let v = d.object(forKey: "quietOn") as? Bool { q.isOn = v }
        if let v = d.object(forKey: "quietStart") as? Int { q.startMinute = v }
        if let v = d.object(forKey: "quietEnd") as? Int { q.endMinute = v }
        return q
    }

    /// The quiet stretch containing `date`, if there is one.
    func stretch(around date: Date, calendar: Calendar) -> (start: Date, end: Date)? {
        guard isOn, startMinute != endMinute else { return nil }
        let today = calendar.startOfDay(for: date)
        for offset in [-1, 0] {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let s = calendar.date(bySettingHour: startMinute / 60, minute: startMinute % 60, second: 0, of: day),
                  let endDay = calendar.date(byAdding: .day, value: endMinute > startMinute ? 0 : 1, to: day),
                  let e = calendar.date(bySettingHour: endMinute / 60, minute: endMinute % 60, second: 0, of: endDay) else { continue }
            if date >= s && date < e { return (s, e) }
        }
        return nil
    }
}

struct PlannedAlert: Equatable {
    var date: Date
    var title: String
    var body: String
    var goalID: UUID
    var isSilent: Bool
}

/// Decides which alerts a goal gets. Alerts always pair the time left with the next step,
/// and never use the word "bomb", because they show on a locked phone in public.
enum AlertPlan {
    static func alerts(for goal: Goal, now: Date, quiet: QuietHours, calendar: Calendar = .gregorianLocal) -> [PlannedAlert] {
        guard goal.isTicking(now) else { return [] }
        let end = goal.end, total = goal.total, day = Stage.day
        var lefts: [TimeInterval] = []
        func repeating(from: TimeInterval, downTo: TimeInterval, every: TimeInterval) {
            var t = from
            while t > downTo { lefts.append(t); t -= every }
        }
        let critical = Stage.threshold(.critical, total: total)
        let hot = Stage.threshold(.hot, total: total), ticking = Stage.threshold(.ticking, total: total)
        if ticking > critical { repeating(from: ticking, downTo: max(hot, critical), every: 7 * day) }
        if hot > critical { repeating(from: hot, downTo: critical, every: 2 * day) }
        repeating(from: critical, downTo: day, every: day)
        lefts.append(contentsOf: [day, 21_600.0, 3_600.0] as [TimeInterval])

        var dates: [Date] = []
        for left in lefts where left < total {
            var date = end.addingTimeInterval(-left)
            if let q = quiet.stretch(around: date, calendar: calendar) {
                // The last few hours cannot wait for morning, so they come just before quiet time instead.
                date = left > day && q.end < end ? q.end : q.start.addingTimeInterval(-60)
            }
            guard date > now, date < end else { continue }
            if !dates.contains(where: { abs($0.timeIntervalSince(date)) < 1800 }) { dates.append(date) }
        }
        var result = dates.sorted().map { date in
            let left = end.timeIntervalSince(date)
            // Quiet hours can land an alert mid-minute; round so "24 h" never reads "23 h 59 min".
            let rounded = (left / 60).rounded() * 60
            let step = goal.nextWire.map { "Next: \($0.text)." } ?? (goal.wires.isEmpty ? "What is the first step?" : "Finish it.")
            return PlannedAlert(date: date, title: goal.name, body: "\(spanText(rounded)) left. \(step)", goalID: goal.id, isSilent: goal.intensity == .calm)
        }
        let zero = quiet.stretch(around: end, calendar: calendar)?.end ?? end
        result.append(PlannedAlert(date: zero, title: goal.name, body: "Time is up. Did you finish?", goalID: goal.id, isSilent: goal.intensity == .calm))
        return result
    }
}

enum Alerts {
    /// iOS keeps at most 64 pending alerts per app, so the soonest ones win.
    static let limit = 60
    private static var pending: Task<Void, Never>?

    /// Returns true the first time, after the person has answered the system question.
    static func askOnce() async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .notDetermined else { return false }
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        return true
    }

    @MainActor
    static func reschedule(_ goals: [Goal], now: Date = .now) {
        let previous = pending
        previous?.cancel()
        pending = Task {
            await previous?.value
            let plan = goals.flatMap { AlertPlan.alerts(for: $0, now: now, quiet: .saved) }.sorted { $0.date < $1.date }.prefix(limit)
            let center = UNUserNotificationCenter.current()
            center.removeAllPendingNotificationRequests()
            for (n, alert) in plan.enumerated() {
                if Task.isCancelled { return }
                let content = UNMutableNotificationContent()
                content.title = alert.title
                content.body = alert.body
                content.sound = alert.isSilent ? nil : .default
                content.userInfo = ["goal": alert.goalID.uuidString]
                let parts = Calendar.gregorianLocal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: alert.date)
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: "alert-\(n)", content: content, trigger: trigger))
            }
        }
    }
}

final class NotificationTaps: NSObject, UNUserNotificationCenterDelegate {
    var open: ((URL) -> Void)?

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let id = response.notification.request.content.userInfo["goal"] as? String,
              let url = URL(string: "timebomb://goal/\(id)") else { return }
        await MainActor.run { open?(url) }
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }
}
