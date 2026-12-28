import SwiftUI
import WidgetKit

enum Route: Hashable { case goal(UUID), history }

struct Toast: Identifiable {
    let id = UUID()
    var message: String
    var undo: (() -> Void)?
}

struct Draft: Identifiable {
    let id = UUID()
    var goalID: UUID?
    var isRearm = false
    var name = ""
    var why = ""
    var end: Date = Draft.preset(days: 30)
    var wires: [Wire] = [Wire(text: ""), Wire(text: ""), Wire(text: "")]
    var intensity = Intensity.tense
    var reason = ""

    var isEdit: Bool { goalID != nil && !isRearm }

    /// A date with no time means the last minute of that day.
    static func preset(days: Int, from now: Date = .now) -> Date {
        let c = Calendar.gregorianLocal
        let day = c.date(byAdding: .day, value: days, to: now) ?? now
        return c.date(bySettingHour: 23, minute: 59, second: 0, of: day) ?? day
    }

    init() {}
    init(editing g: Goal) {
        goalID = g.id; name = g.name; why = g.why; end = g.end; intensity = g.intensity
        wires = g.wires.isEmpty ? [Wire(text: "")] : g.wires
    }
    init(rearming g: Goal) {
        self.init(editing: g)
        isRearm = true
        end = Self.preset(days: 30)
        if g.status == .won { wires = wires.map { Wire(text: $0.text) } }
    }
}

@MainActor
final class Store: ObservableObject {
    @Published private(set) var goals: [Goal] = []
    @Published private(set) var loadFailed = false
    @Published private(set) var saveFailed = false
    @Published var path: [Route] = []
    @Published var draft: Draft?
    @Published var toast: Toast?
    @Published var showWidgetHelp = false
    @Published var showSettings = false
    /// Until this moment the countdown shows its coolest colour, as relief for cutting a wire.
    @Published var coolUntil = Date.distantPast

    private let file: URL?
    private let syncsSystem: Bool

    init(file: URL? = GoalFile.url, syncsSystem: Bool = true) {
        self.file = file
        self.syncsSystem = syncsSystem
        #if DEBUG
        if syncsSystem { Samples.applyIfAsked(file: file) }
        #endif
        load()
    }

    func load() {
        if let saved = GoalFile.load(from: file) { goals = saved; loadFailed = false } else { loadFailed = true }
    }

    func goal(_ id: UUID) -> Goal? { goals.first { $0.id == id } }

    private func change(_ id: UUID, _ edit: (inout Goal) -> Void) {
        guard let i = goals.firstIndex(where: { $0.id == id }) else { return }
        edit(&goals[i])
        commit()
    }

    private func commit() {
        // Never overwrite a file that could not be read.
        guard !loadFailed else { return }
        do { try GoalFile.save(goals, to: file); saveFailed = false } catch { saveFailed = true }
        syncSystem()
    }

    func retrySave() { commit() }

    /// Everything outside the app that mirrors the goals: widget, alerts, lock screen countdown.
    func syncSystem() {
        guard syncsSystem, !loadFailed else { return }
        WidgetCenter.shared.reloadAllTimelines()
        Alerts.reschedule(goals)
        LiveCountdowns.sync(goals)
    }

    // MARK: Actions

    func cut(_ wire: Wire, in id: UUID) {
        guard let g = goal(id), let i = g.wires.firstIndex(where: { $0.id == wire.id }), !g.wires[i].isCut, g.isTicking(.now) else { return }
        change(id) { $0.wires[i].isCut = true }
        if goal(id)?.nextWire == nil { finish(id); return }
        Feedback.snip()
        coolUntil = .now.addingTimeInterval(1.5)
        toast = Toast(message: "Wire cut. One step closer.") { [weak self] in self?.rejoin(wire, in: id) }
    }

    func rejoin(_ wire: Wire, in id: UUID) {
        change(id) { g in if let i = g.wires.firstIndex(where: { $0.id == wire.id }) { g.wires[i].isCut = false } }
    }

    func addWire(_ text: String, to id: UUID) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let g = goal(id), g.wires.count < Goal.maxWires else { return }
        change(id) { $0.wires.append(Wire(text: text)) }
    }

    func finish(_ id: UUID, now: Date = .now) {
        change(id) { g in
            g.spare = g.end > now ? g.left(now) : nil
            g.status = .won
            g.closedAt = now
        }
        toast = nil
        Feedback.defused()
    }

    func undoFinish(_ id: UUID) {
        change(id) { g in
            g.status = .live; g.closedAt = nil; g.spare = nil
            if g.nextWire == nil, let last = g.wires.indices.last { g.wires[last].isCut = false }
        }
    }

    func letGo(_ id: UUID) {
        change(id) { $0.status = .lost; $0.closedAt = .now }
        path = []
        toast = Toast(message: "Let go. It is in your history.") { [weak self] in
            self?.change(id) { $0.status = .live; $0.closedAt = nil }
        }
    }

    func delete(_ id: UUID) {
        guard let i = goals.firstIndex(where: { $0.id == id }) else { return }
        let gone = goals.remove(at: i)
        path = []
        commit()
        toast = Toast(message: "Goal deleted.") { [weak self] in
            guard let self else { return }
            self.goals.insert(gone, at: min(i, self.goals.count))
            self.commit()
        }
    }

    func deadlineMoved(_ d: Draft) -> Bool {
        guard d.isEdit, let g = d.goalID.flatMap(goal) else { return false }
        return abs(g.end.timeIntervalSince(d.end)) >= 60
    }

    func problem(with d: Draft, now: Date = .now) -> String? {
        if d.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Give the goal a name first." }
        let keepsOldDeadline = d.isEdit && !deadlineMoved(d)
        if !keepsOldDeadline && d.end <= now { return "That deadline has already passed. Pick a later one." }
        if deadlineMoved(d) && d.reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Say why the deadline is moving." }
        return nil
    }

    /// Saves the draft. Returns false, changing nothing, if the draft has a problem.
    @discardableResult
    func submit(_ d: Draft, now: Date = .now) -> Bool {
        guard problem(with: d, now: now) == nil else { return false }
        let name = d.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let why = d.why.trimmingCharacters(in: .whitespacesAndNewlines)
        let wires = d.wires.compactMap { w -> Wire? in
            var w = w
            w.text = w.text.trimmingCharacters(in: .whitespacesAndNewlines)
            return w.text.isEmpty ? nil : w
        }
        if let id = d.goalID, let old = goal(id) {
            let moved = deadlineMoved(d)
            change(id) { g in
                g.name = name; g.why = why; g.wires = wires; g.intensity = d.intensity
                if d.isRearm {
                    if old.status != .won { g.scars += 1 }
                    g.start = now; g.deadline = Deadline(d.end); g.status = .live; g.closedAt = nil; g.spare = nil
                } else if moved {
                    g.deadline = Deadline(d.end); g.scars += 1; g.lastMoveReason = d.reason
                }
            }
            if d.isRearm { armed(id) }
        } else {
            let g = Goal(name: name, why: why, start: now, deadline: Deadline(d.end), wires: wires, intensity: d.intensity)
            goals.append(g)
            commit()
            armed(g.id)
        }
        draft = nil
        return true
    }

    private func armed(_ id: UUID) {
        path = [.goal(id)]
        guard syncsSystem else { return }
        Feedback.armed()
        toast = Toast(message: "Armed. The clock is running.")
        Task {
            let first = await Alerts.askOnce()
            if first { syncSystem(); showWidgetHelp = true }
        }
    }

    func open(_ url: URL) {
        guard url.scheme == "timebomb" else { return }
        showWidgetHelp = false; showSettings = false
        if url.host == "goal", let id = UUID(uuidString: url.lastPathComponent), goal(id) != nil {
            draft = nil; path = [.goal(id)]
        } else if url.host == "new" {
            path = []; draft = Draft()
        }
    }
}
