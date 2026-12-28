import Foundation

struct Wire: Codable, Identifiable, Hashable {
    var id = UUID()
    var text: String
    var isCut = false
}

/// A deadline as the wall clock shows it, so it stays "11:59 PM on 3 March" when the time zone changes.
struct Deadline: Codable, Hashable {
    var year, month, day, hour, minute: Int
    /// Only ever non-zero for debug samples; people pick minutes.
    var second = 0

    init(_ date: Date, calendar: Calendar = .gregorianLocal) {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        year = c.year!; month = c.month!; day = c.day!; hour = c.hour!; minute = c.minute!; second = c.second!
    }

    func date(in calendar: Calendar = .gregorianLocal) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second)) ?? .distantFuture
    }
}

extension Calendar {
    static var gregorianLocal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }
}

enum Intensity: Int, Codable, CaseIterable, Identifiable {
    case calm, tense, brutal
    var id: Int { rawValue }
    var name: String { ["Calm", "Tense", "Brutal"][rawValue] }
    var explanation: String {
        ["Colour and numbers only. No pulsing, no sound, no vibration.",
         "The bomb pulses once Hot. Ticking starts at the halfway point.",
         "Pulses from the halfway point, and shakes when Critical."][rawValue]
    }
}

enum Stage: Int, Codable, CaseIterable, Comparable {
    case lit, ticking, hot, critical
    var name: String { ["Lit", "Ticking", "Hot", "Critical"][rawValue] }
    static func < (a: Stage, b: Stage) -> Bool { a.rawValue < b.rawValue }

    static let day: TimeInterval = 86_400

    /// Time left at which each stage begins, for a goal of this total length.
    static func threshold(_ stage: Stage, total: TimeInterval) -> TimeInterval {
        switch stage {
        case .lit: total
        case .ticking: total * 0.5
        case .hot: total * 0.2
        case .critical: max(total * 0.05, day)
        }
    }

    static func at(left: TimeInterval, total: TimeInterval) -> Stage {
        for stage in [Stage.critical, .hot, .ticking] where left <= threshold(stage, total: total) { return stage }
        return .lit
    }
}

enum Status: String, Codable { case live, won, lost }

struct Goal: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var why = ""
    var start: Date
    var deadline: Deadline
    var wires: [Wire] = []
    var intensity = Intensity.tense
    var scars = 0
    var lastMoveReason: String?
    var status = Status.live
    var closedAt: Date?
    var spare: TimeInterval?

    static let maxWires = 7

    var end: Date { deadline.date() }
    var total: TimeInterval { max(1, end.timeIntervalSince(start)) }
    func left(_ now: Date) -> TimeInterval { max(0, end.timeIntervalSince(now)) }
    func isUp(_ now: Date) -> Bool { status == .live && end <= now }
    func isTicking(_ now: Date) -> Bool { status == .live && end > now }
    func fraction(_ now: Date) -> Double { min(1, left(now) / total) }
    func stage(_ now: Date) -> Stage { Stage.at(left: left(now), total: total) }
    var cutCount: Int { wires.filter(\.isCut).count }
    var nextWire: Wire? { wires.first { !$0.isCut } }
    var finishedLate: Bool { status == .won && spare == nil }
}

/// Time left split into whole days and the clock under them.
struct TimeParts: Equatable {
    var days, hours, minutes, seconds: Int

    init(left: TimeInterval) {
        // Rounding guards against 59.9999 showing as a skipped second.
        let s = Int((left - 0.001).rounded(.up))
        days = s / 86_400; hours = s / 3600 % 24; minutes = s / 60 % 60; seconds = s % 60
    }
    var clock: String { String(format: "%02d:%02d:%02d", hours, minutes, seconds) }
    var dayWord: String { days == 1 ? "day" : "days" }
}

func spanText(_ t: TimeInterval) -> String {
    let m = Int(t / 60), d = m / 1440, h = m / 60 % 24
    if d > 0 { return "\(d) \(d == 1 ? "day" : "days")" + (h > 0 ? " \(h) h" : "") }
    if h > 0 { return m % 60 > 0 ? "\(h) h \(m % 60) min" : (h == 1 ? "1 hour" : "\(h) hours") }
    if m > 0 { return "\(m) min" }
    return "\(Int(t.rounded(.up))) seconds"
}

extension Array where Element == Goal {
    /// Live goals, including ones whose time is up and still need an answer. Most urgent first.
    var active: [Goal] { filter { $0.status == .live }.sorted { $0.end < $1.end } }
}
