#if DEBUG
import Foundation

/// Launch with "-samples demo" to replace the goals with samples, or "-samples empty" to clear them.
/// "-samples 90,5400" makes goals with that many seconds left. Debug builds only.
enum Samples {
    static func applyIfAsked(file: URL?, now: Date = .now) {
        guard let kind = UserDefaults.standard.string(forKey: "samples") else { return }
        func make(_ name: String, _ why: String, left: TimeInterval, total: TimeInterval, _ wires: [(String, Bool)]) -> Goal {
            let end = now.addingTimeInterval(left.rounded())
            return Goal(name: name, why: why, start: end.addingTimeInterval(-total), deadline: Deadline(end), wires: wires.map { Wire(text: $0.0, isCut: $0.1) })
        }
        let day = 86_400.0
        let run: [(String, Bool)] = [("Buy proper shoes", true), ("Run 5 km without stopping", true), ("Run 12 km without stopping", true), ("Run 18 km without stopping", false), ("Finish the race", false)]
        var goals: [Goal] = []
        switch kind {
        case "empty": break
        case "demo":
            goals = [
                make("Run a half marathon", "To prove I can", left: 12.34 * day, total: 90 * day, run),
                make("Pass the language exam", "So I can work abroad", left: 134.6 * day, total: 200 * day, [("Book the exam", true), ("Finish the grammar book", true), ("Learn 1,500 words", false), ("Two mock papers", false), ("Sit the exam", false)]),
                make("Launch my website", "People keep asking for it", left: 25.2 * day, total: 60 * day, [("Buy the domain", true), ("Write the pages", false), ("Build it", false), ("Put it live", false)]),
            ]
        default:
            goals = kind.split(separator: ",").compactMap { Double($0) }.map {
                make("Run a half marathon", "To prove I can", left: $0, total: max($0 * 1.2, 30 * day), run)
            }
        }
        try? GoalFile.save(goals, to: file)
    }
}
#endif
