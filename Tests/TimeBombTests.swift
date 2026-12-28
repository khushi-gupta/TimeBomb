import XCTest
@testable import TimeBomb

final class TimeBombTests: XCTestCase {
    let day = 86_400.0
    let utc: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()

    func goal(left: TimeInterval, total: TimeInterval, now: Date, wires: [Wire] = []) -> Goal {
        let end = now.addingTimeInterval(left)
        return Goal(name: "G", start: end.addingTimeInterval(-total), deadline: Deadline(end), wires: wires)
    }
    var now: Date { Date(timeIntervalSinceReferenceDate: 820_000_000) }

    func testStages() {
        let t = 100 * day
        XCTAssertEqual(Stage.at(left: 51 * day, total: t), .lit)
        XCTAssertEqual(Stage.at(left: 50 * day, total: t), .ticking)
        XCTAssertEqual(Stage.at(left: 20 * day, total: t), .hot)
        XCTAssertEqual(Stage.at(left: 5 * day, total: t), .critical)
        XCTAssertEqual(Stage.at(left: 0.9 * day, total: 5 * day), .critical, "last 24 hours always count")
        XCTAssertEqual(Stage.at(left: 0.5 * day, total: 0.5 * day), .critical)
    }

    func testTimeParts() {
        let p = TimeParts(left: 2 * day + 3 * 3600 + 4 * 60 + 5)
        XCTAssertEqual(p.days, 2); XCTAssertEqual(p.clock, "03:04:05")
        XCTAssertEqual(TimeParts(left: 0).clock, "00:00:00")
    }

    func testDeadlineKeepsLocalTimeWhenTimeZoneChanges() {
        var tokyo = utc; tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let d = Deadline(now, calendar: utc)
        XCTAssertEqual(d.date(in: utc).timeIntervalSince(d.date(in: tokyo)), 9 * 3600)
    }

    /// The riskiest part of the widget: days plus clock must equal the real time left, on both sides of every redraw.
    func testWidgetNeverShowsTheWrongTime() {
        let g = goal(left: 5.4 * day, total: 30 * day, now: now)
        let dates = WidgetSchedule.dates(for: g, from: now, horizon: 10 * day)
        XCTAssertEqual(dates.first, now); XCTAssertEqual(dates.last, g.end)
        for (a, b) in zip(dates, dates.dropFirst()) {
            let days = Double(WidgetSchedule.daysShown(g.end.timeIntervalSince(a))), clockEnd = WidgetSchedule.clockEnd(for: g, at: a)
            for t in [a, a.addingTimeInterval(1), b.addingTimeInterval(-1)] {
                let clock = clockEnd.timeIntervalSince(t)
                XCTAssertTrue(clock >= 0 && clock <= day, "clock out of range: \(clock)")
                XCTAssertEqual(days * day + clock, g.end.timeIntervalSince(t), accuracy: 0.001)
            }
        }
        for k in 1...5 { XCTAssertTrue(dates.contains(g.end.addingTimeInterval(-Double(k) * day)), "no redraw as day \(k) ends") }
    }

    func testWidgetClockAlwaysReadsAsHoursMinutesSeconds() {
        let g = goal(left: 2.4 * day, total: 30 * day, now: now)
        let dates = WidgetSchedule.dates(for: g, from: now)
        for (a, b) in zip(dates, dates.dropFirst()) {
            let clockEnd = WidgetSchedule.clockEnd(for: g, at: a)
            for t in [a.addingTimeInterval(0.5), b.addingTimeInterval(-0.5)] {
                let s = Int(clockEnd.timeIntervalSince(t))
                let system = s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
                XCTAssertEqual(WidgetSchedule.padding(clockLeft: clockEnd.timeIntervalSince(a)) + system, String(format: "%02d:%02d:%02d", s / 3600, s / 60 % 60, s % 60))
            }
        }
    }

    func testAlertsRespectQuietHoursAndNameTheNextStep() {
        let n = utc.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 12))!
        let end = utc.date(from: DateComponents(year: 2027, month: 3, day: 1, hour: 23, minute: 59))!
        var g = Goal(name: "Exam", start: n, deadline: Deadline(end), wires: [Wire(text: "Book it")])
        let alerts = AlertPlan.alerts(for: g, now: n, quiet: QuietHours(), calendar: utc)
        XCTAssertGreaterThan(alerts.count, 5)
        for a in alerts {
            XCTAssertNil(QuietHours().stretch(around: a.date, calendar: utc), "\(a)")
            XCTAssertFalse((a.title + a.body).lowercased().contains("bomb"))
        }
        XCTAssertTrue(alerts.dropLast().allSatisfy { $0.body.contains("Next: Book it.") && $0.date < g.end })
        XCTAssertEqual(alerts.last?.body, "Time is up. Did you finish?")
        XCTAssertGreaterThanOrEqual(alerts.last!.date, g.end)
        g.status = .won
        XCTAssertTrue(AlertPlan.alerts(for: g, now: n, quiet: QuietHours(), calendar: utc).isEmpty)
    }

    func testAlertsWithoutQuietHoursHitTheFinalMarks() {
        let g = goal(left: 10 * day, total: 10 * day, now: now)
        let lefts: [TimeInterval] = AlertPlan.alerts(for: g, now: now, quiet: QuietHours(isOn: false)).map { g.end.timeIntervalSince($0.date) }
        for mark: TimeInterval in [5 * day, 2 * day, day, 21_600, 3600, 0] { XCTAssertTrue(lefts.contains(mark), "missing \(mark) in \(lefts)") }
    }

    @MainActor func testStoreFlow() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let s = Store(file: file, syncsSystem: false)
        var d = Draft()
        XCTAssertFalse(s.submit(d), "needs a name")
        d.name = "Run"; d.wires = [Wire(text: "a"), Wire(text: " "), Wire(text: "b")]
        XCTAssertTrue(s.submit(d))
        let id = try XCTUnwrap(s.goals.first?.id)
        XCTAssertEqual(s.goals[0].wires.count, 2)

        // Moving the deadline needs a reason and leaves a scar.
        var e = Draft(editing: s.goals[0]); e.end = Draft.preset(days: 40)
        XCTAssertFalse(s.submit(e)); e.reason = "ill"; XCTAssertTrue(s.submit(e))
        XCTAssertEqual(s.goals[0].scars, 1)

        // Cutting every wire defuses it, and it survives a relaunch.
        for w in s.goals[0].wires { s.cut(w, in: id) }
        XCTAssertEqual(s.goals[0].status, .won); XCTAssertNotNil(s.goals[0].spare)
        XCTAssertEqual(Store(file: file, syncsSystem: false).goals, s.goals)
        s.undoFinish(id)
        XCTAssertEqual(s.goals[0].cutCount, 1)
        s.delete(id); XCTAssertTrue(s.goals.isEmpty); s.toast?.undo?(); XCTAssertEqual(s.goals.count, 1)
    }

    @MainActor func testUnreadableFileIsNeverOverwritten() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("broken".utf8).write(to: file)
        let s = Store(file: file, syncsSystem: false)
        XCTAssertTrue(s.loadFailed)
        var d = Draft(); d.name = "x"; s.submit(d)
        XCTAssertEqual(try Data(contentsOf: file), Data("broken".utf8))
    }
}
