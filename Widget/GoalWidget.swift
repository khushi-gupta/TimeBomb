import AppIntents
import SwiftUI
import WidgetKit

struct GoalEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Most urgent"
    static let defaultQuery = GoalQuery()
    var id: UUID
    var name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct GoalQuery: EntityQuery {
    private var active: [GoalEntity] { (GoalFile.load() ?? []).active.map { GoalEntity(id: $0.id, name: $0.name) } }
    func entities(for identifiers: [UUID]) async throws -> [GoalEntity] { active.filter { identifiers.contains($0.id) } }
    func suggestedEntities() async throws -> [GoalEntity] { active }
}

struct ChooseGoalIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose a goal"
    static let description = IntentDescription("Leave the goal empty to always show the most urgent one.")
    @Parameter(title: "Goal") var goal: GoalEntity?
}

struct GoalEntry: TimelineEntry {
    var date: Date
    var goal: Goal?
    var unreadable = false
}

struct GoalProvider: AppIntentTimelineProvider {
    static let sample = Goal(
        name: "Run a half marathon", start: Date().addingTimeInterval(-60 * 86_400),
        deadline: Deadline(Date().addingTimeInterval(12.34 * 86_400)),
        wires: [Wire(text: "Run 5 km", isCut: true), Wire(text: "Run 12 km", isCut: true), Wire(text: "Run 18 km without stopping")])

    func placeholder(in context: Context) -> GoalEntry { GoalEntry(date: .now, goal: Self.sample) }

    func snapshot(for configuration: ChooseGoalIntent, in context: Context) async -> GoalEntry {
        let entry = entry(for: configuration)
        return context.isPreview && entry.goal == nil ? GoalEntry(date: .now, goal: Self.sample) : entry
    }

    func timeline(for configuration: ChooseGoalIntent, in context: Context) async -> Timeline<GoalEntry> {
        let first = entry(for: configuration)
        guard let goal = first.goal else {
            return Timeline(entries: [first], policy: first.unreadable ? .after(.now.addingTimeInterval(900)) : .never)
        }
        guard goal.isTicking(first.date) else { return Timeline(entries: [first], policy: .never) }
        let dates = WidgetSchedule.dates(for: goal, from: first.date)
        return Timeline(entries: dates.map { GoalEntry(date: $0, goal: goal) }, policy: dates.last == goal.end ? .never : .atEnd)
    }

    private func entry(for configuration: ChooseGoalIntent) -> GoalEntry {
        guard let goals = GoalFile.load() else { return GoalEntry(date: .now, goal: nil, unreadable: true) }
        let active = goals.active
        // Fall back to the most urgent goal once the chosen one is finished or deleted.
        return GoalEntry(date: .now, goal: active.first { $0.id == configuration.goal?.id } ?? active.first)
    }
}

struct GoalWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "GoalWidget", intent: ChooseGoalIntent.self, provider: GoalProvider()) { entry in
            GoalWidgetRoot(entry: entry)
        }
        .configurationDisplayName("Goal countdown")
        .description("The time left on one goal, ticking down.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct GoalWidgetRoot: View {
    @Environment(\.widgetFamily) private var family
    var entry: GoalEntry

    var body: some View {
        switch family {
        case .accessoryRectangular, .accessoryCircular, .accessoryInline: LockScreenView(entry: entry)
        default: GoalWidgetView(entry: entry)
        }
    }
}

struct GoalWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: GoalEntry

    var body: some View {
        Group {
            if let goal = entry.goal {
                if family == .systemMedium { medium(goal) } else { small(goal) }
            } else {
                empty
            }
        }
        .foregroundStyle(Color.ink)
        .widgetURL(URL(string: entry.goal.map { "timebomb://goal/\($0.id.uuidString)" } ?? "timebomb://new"))
        .containerBackground(for: .widget) { background }
    }

    private var background: Color {
        guard let goal = entry.goal else { return Stage.lit.color }
        return goal.isUp(entry.date) ? Stage.critical.color : goal.stage(entry.date).color
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.unreadable ? "Open the app" : "Nothing ticking").font(.digits(28))
            Text(entry.unreadable ? "Your goals could not be read." : "What do you want, and by when?").font(.subheadline.weight(.medium))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func small(_ goal: Goal) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(goal.name).font(.footnote.weight(.semibold)).lineLimit(1)
            Spacer(minLength: 2)
            TimeLeft(goal: goal, date: entry.date)
            Spacer(minLength: 4)
            Bar(value: goal.fraction(entry.date))
        }
    }

    private func medium(_ goal: Goal) -> some View {
        VStack(spacing: 10) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(goal.name).font(.footnote.weight(.semibold)).lineLimit(1)
                    Spacer(minLength: 0)
                    TimeLeft(goal: goal, date: entry.date)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 3) {
                    if goal.isUp(entry.date) {
                        Text("Did you finish?").font(.callout.weight(.bold))
                    } else if let next = goal.nextWire {
                        Text("Next wire").font(.footnote.weight(.medium))
                        Text(next.text).font(.callout.weight(.bold)).lineLimit(3).minimumScaleFactor(0.85)
                    } else {
                        Text("What is the first step?").font(.callout.weight(.bold))
                    }
                    if !goal.wires.isEmpty {
                        Text("\(goal.cutCount) of \(goal.wires.count) wires cut").font(.footnote.weight(.medium))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Bar(value: goal.fraction(entry.date))
        }
    }
}

/// Hours, minutes and seconds, ticked by the system and always padded to 00:00:00.
func tickingClock(from date: Date, until end: Date) -> Text {
    Text("\(WidgetSchedule.padding(clockLeft: end.timeIntervalSince(date)))\(Text(timerInterval: min(date, end)...end, countsDown: true))")
}

/// Big day count over a clock the system ticks every second.
struct TimeLeft: View {
    var goal: Goal
    var date: Date

    var body: some View {
        let left = goal.end.timeIntervalSince(date)
        let days = WidgetSchedule.daysShown(left)
        let clockEnd = WidgetSchedule.clockEnd(for: goal, at: date)
        if left <= 0 {
            Text("Time is up").font(.digits(34)).minimumScaleFactor(0.7)
        } else if days > 0 {
            VStack(alignment: .leading, spacing: -4) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("\(days)").font(.digits(60))
                    Text(days == 1 ? "day" : "days").font(.digits(22))
                }
                .lineLimit(1).minimumScaleFactor(0.6)
                clock(until: clockEnd, size: 28)
            }
            .accessibilityElement(children: .combine)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                clock(until: clockEnd, size: 40)
                Text("left").font(.digits(18))
            }
        }
    }

    private func clock(until end: Date, size: CGFloat) -> some View {
        tickingClock(from: date, until: end)
            .font(.digits(size)).lineLimit(1).multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
