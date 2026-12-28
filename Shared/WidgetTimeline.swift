import Foundation

/// When the widget must be redrawn. The seconds tick by themselves; everything else
/// (day count, colour, bar) only changes on the dates returned here.
enum WidgetSchedule {
    static func dates(for goal: Goal, from now: Date, horizon: TimeInterval = 3 * 86_400) -> [Date] {
        var dates: Set<Date> = [now]
        let end = goal.end, limit = min(end, now.addingTimeInterval(horizon))
        func add(_ d: Date) { if d > now && d <= limit { dates.insert(d) } }
        var k = 0.0
        while k <= Double(Int(goal.left(now) / 86_400)) {            // each moment the day count drops
            let d = end.addingTimeInterval(-k * 86_400)
            if d <= now { break }
            add(d); k += 1
            for left in paddingChanges { add(d.addingTimeInterval(-left)) }
        }
        for s in Stage.allCases { add(end.addingTimeInterval(-Stage.threshold(s, total: goal.total))) }
        var step = now.addingTimeInterval(2 * 3600)                  // the bar creeps along
        while step < limit { add(step); step.addTimeInterval(2 * 3600) }
        return dates.sorted()
    }

    /// The system clock drops leading zeros, so "3 days 4:42" could mean hours or minutes.
    /// These are the moments it loses a digit, and `padding` is what to put back in front of it.
    static let paddingChanges: [TimeInterval] = [36_000, 3_600, 600]
    static func padding(clockLeft: TimeInterval) -> String {
        clockLeft > 36_000 ? "" : clockLeft > 3_600 ? "0" : clockLeft > 600 ? "00:" : "00:0"
    }

    /// The range the ticking clock covers at `date`: up to the next drop in the day count.
    static func clockEnd(for goal: Goal, at date: Date) -> Date {
        let left = goal.end.timeIntervalSince(date)
        return goal.end.addingTimeInterval(-Double(daysShown(left)) * 86_400)
    }

    /// Whole days left. Exactly N days left reads as N-1 days and a 24-hour clock about to tick down,
    /// because the redraw lands on that instant and the clock has to run from there.
    static func daysShown(_ left: TimeInterval) -> Int { max(0, Int((left / 86_400 - 1e-6).rounded(.up)) - 1) }
}
