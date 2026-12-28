import ActivityKit
import SwiftUI
import WidgetKit

struct CountdownLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CountdownAttributes.self) { context in
            let a = context.attributes
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.name).font(.subheadline.weight(.bold)).lineLimit(1)
                        Text(context.isStale ? "Did you finish?" : context.state.nextWire.map { "Next: \($0)" } ?? "Finish it")
                            .font(.footnote.weight(.medium)).lineLimit(2).opacity(0.85)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if context.isStale {
                        Text("Time is up").font(.digits(30))
                    } else {
                        ClockText(end: a.end).font(.digits(42)).frame(width: 140)
                    }
                }
                Burn(end: a.end)
            }
            .padding(16)
            .foregroundStyle(Color.cream)
            .activityBackgroundTint(.ink)
            .activitySystemActionForegroundColor(.cream)
            .widgetURL(link(a))
        } dynamicIsland: { context in
            let a = context.attributes
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.state.name).font(.subheadline.weight(.bold)).lineLimit(2).padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    ClockText(end: a.end).font(.digits(34)).foregroundStyle(Color.fire).frame(width: 116)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(context.isStale ? "Time is up. Did you finish?" : context.state.nextWire.map { "Next: \($0)" } ?? "Finish it")
                            .font(.footnote.weight(.medium)).lineLimit(1)
                        Burn(end: a.end)
                    }
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                Image(systemName: "flame.fill").foregroundStyle(Color.fire)
            } compactTrailing: {
                ClockText(end: a.end).font(.digits(15)).foregroundStyle(Color.fire).frame(width: 54)
            } minimal: {
                Image(systemName: "flame.fill").foregroundStyle(Color.fire)
            }
            .widgetURL(link(a))
            .keylineTint(.fire)
        }
    }

    private func link(_ a: CountdownAttributes) -> URL? { URL(string: "timebomb://goal/\(a.goalID.uuidString)") }
}

private struct ClockText: View {
    var end: Date
    var body: some View {
        Text(timerInterval: end.addingTimeInterval(-CountdownAttributes.window)...end, countsDown: true)
            .lineLimit(1).minimumScaleFactor(0.6).multilineTextAlignment(.trailing)
    }
}

/// The last hours burning away; the system animates this without the app running.
private struct Burn: View {
    var end: Date
    var body: some View {
        ProgressView(timerInterval: end.addingTimeInterval(-CountdownAttributes.window)...end, countsDown: true) {} currentValueLabel: {}
            .progressViewStyle(.linear).tint(.fire)
    }
}
