import SwiftUI

struct BombListView: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        TimelineView(.periodic(from: wholeSecond, by: 1)) { t in content(now: max(t.date, .now)) }
            .background(Color.ink.ignoresSafeArea())
            .foregroundStyle(Color.cream)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $store.showSettings) { SettingsView() }
    }

    private func content(now: Date) -> some View {
        let active = store.goals.active
        return VStack(spacing: 0) {
            HStack {
                Text(active.isEmpty ? "Nothing ticking" : "\(active.count) live \(active.count == 1 ? "bomb" : "bombs")")
                    .font(.digits(34)).accessibilityAddTraits(.isHeader)
                Spacer()
                HStack(spacing: 4) {
                    NavigationLink(value: Route.history) { icon("clock.arrow.circlepath") }.accessibilityLabel("History")
                    Button { store.showSettings = true } label: { icon("gearshape") }.accessibilityLabel("Settings")
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, 20).padding(.trailing, 10).padding(.top, 8)

            ScrollView {
                VStack(spacing: 14) {
                    if store.loadFailed || store.saveFailed { problem }
                    ForEach(active) { goal in
                        NavigationLink(value: Route.goal(goal.id)) { GoalCard(goal: goal, now: now) }.buttonStyle(.plain)
                    }
                    if active.isEmpty && !store.loadFailed { welcome }
                }
                .padding(20)
            }
            Button("Add a goal") { store.draft = Draft() }
                .buttonStyle(BlockButton(fill: .cream, text: .ink))
                .disabled(store.loadFailed)
                .padding(.horizontal, 20).padding(.bottom, 8)
        }
    }

    private func icon(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 21, weight: .semibold)).frame(width: 44, height: 44).contentShape(.rect)
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What do you want, and by when?").font(.digits(40)).fixedSize(horizontal: false, vertical: true)
            Text("Every goal is a bomb with a lit fuse. The only way to stop the clock is to finish.").font(.body)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 24)
    }

    private var problem: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(store.loadFailed ? "Your goals could not be read. Nothing has been changed or deleted." : "Your last change could not be saved.")
                .font(.callout.weight(.semibold))
            Button("Try again") { store.loadFailed ? store.load() : store.retrySave() }.buttonStyle(LinkButton(color: .cream))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct GoalCard: View {
    var goal: Goal
    var now: Date

    var body: some View {
        let p = TimeParts(left: goal.left(now)), stage = goal.stage(now)
        VStack(alignment: .leading, spacing: 2) {
            Text(goal.name).font(.headline).multilineTextAlignment(.leading)
            if goal.isUp(now) {
                Text("Time is up").font(.digits(36))
                Text("Did you finish?").font(.subheadline.weight(.medium))
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(p.days > 0 ? "\(p.days)" : p.clock).font(.digits(48))
                    Text(p.days > 0 ? "\(p.dayWord)  \(p.clock)" : "left").font(.digits(23))
                }
                .lineLimit(1).minimumScaleFactor(0.6)
                HStack {
                    Text(stage.name)
                    Spacer()
                    Text(goal.wires.isEmpty ? "No wires yet" : "\(goal.cutCount) of \(goal.wires.count) wires cut")
                }
                .font(.subheadline.weight(.medium))
                Bar(value: goal.fraction(now)).padding(.top, 6)
            }
        }
        .foregroundStyle(Color.ink)
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(goal.isUp(now) ? Stage.critical.color : stage.color, in: .rect(cornerRadius: 16))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
