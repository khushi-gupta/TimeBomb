import SwiftUI
import WidgetKit

/// The Lock Screen sizes. iOS draws these in one colour of its own, so they carry no stage colour.
struct LockScreenView: View {
    @Environment(\.widgetFamily) private var family
    var entry: GoalEntry

    private var left: TimeInterval { entry.goal.map { $0.end.timeIntervalSince(entry.date) } ?? 0 }
    private var days: Int { WidgetSchedule.daysShown(left) }
    private var dayWord: String { days == 1 ? "day" : "days" }
    private var emptyText: String { entry.unreadable ? "Open the app" : "Nothing ticking" }

    var body: some View {
        Group {
            switch family {
            case .accessoryInline: inline
            case .accessoryCircular: circular
            default: rectangular
            }
        }
        .widgetURL(URL(string: entry.goal.map { "timebomb://goal/\($0.id.uuidString)" } ?? "timebomb://new"))
        .containerBackground(for: .widget) { Color.clear }
    }

    private func clock(_ goal: Goal) -> Text {
        tickingClock(from: entry.date, until: WidgetSchedule.clockEnd(for: goal, at: entry.date))
    }

    @ViewBuilder private var rectangular: some View {
        if let goal = entry.goal {
            VStack(alignment: .leading, spacing: 2) {
                Text(goal.name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                Group {
                    if left <= 0 { Text("Time is up") }
                    else if days > 0 { Text("\(days) \(dayWord) \(clock(goal))") }
                    else { clock(goal) }
                }
                .font(.digits(days > 0 ? 23 : 28)).lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .widgetAccentable()
                Bar(value: goal.fraction(entry.date), track: .primary.opacity(0.3), fill: .primary, height: 5)
            }
            .accessibilityElement(children: .combine)
        } else {
            VStack(alignment: .leading) {
                Text(emptyText).font(.headline)
                Text(entry.unreadable ? "Goals could not be read." : "What do you want?").font(.footnote)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private var circular: some View {
        if let goal = entry.goal {
            ZStack {
                AccessoryWidgetBackground().clipShape(.circle)
                Circle().stroke(.primary.opacity(0.3), lineWidth: 5).padding(2.5)
                Circle().trim(from: 0, to: goal.fraction(entry.date))
                    .stroke(.primary, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90)).padding(2.5)
                    .widgetAccentable()
                if left <= 0 {
                    Text("Time\nis up").font(.digits(14)).multilineTextAlignment(.center)
                } else if days > 0 {
                    VStack(spacing: -3) {
                        Text("\(days)").font(.digits(24)).lineLimit(1).minimumScaleFactor(0.6)
                        Text(dayWord).font(.digits(11))
                    }
                    .padding(9)
                } else {
                    clock(goal).font(.digits(14)).multilineTextAlignment(.center).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 7)
                }
            }
            .accessibilityElement(children: .combine)
        } else {
            ZStack { AccessoryWidgetBackground().clipShape(.circle); Image(systemName: "flame.fill") }.accessibilityLabel(emptyText)
        }
    }

    @ViewBuilder private var inline: some View {
        if let goal = entry.goal {
            if left <= 0 { Text("Time is up: \(goal.name)") }
            else if days > 0 { Text("\(days) \(dayWord): \(goal.name)") }
            else { Text("\(clock(goal)) \(goal.name)") }
        } else {
            Text(emptyText)
        }
    }
}
