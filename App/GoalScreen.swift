import SwiftUI

/// Shows one goal in whatever state it is in: ticking, out of time, or defused.
struct GoalScreen: View {
    @EnvironmentObject private var store: Store
    var id: UUID
    @State private var flash = 0.0

    var body: some View {
        TimelineView(.periodic(from: wholeSecond, by: 1)) { t in
            let now = max(t.date, .now)
            ZStack {
                if let goal = store.goal(id) {
                    if goal.status == .won { DefusedView(goal: goal) }
                    else if goal.isUp(now) { TimeUpView(goal: goal) }
                    else if goal.status == .live { CountdownView(goal: goal, now: now) }
                    else { Color.ink.ignoresSafeArea() }
                } else {
                    Color.ink.ignoresSafeArea()
                }
            }
            .onChange(of: store.goal(id)?.isUp(now) ?? false) { was, isUp in
                guard isUp && !was else { return }
                Feedback.detonated()
                store.objectWillChange.send()
                store.syncSystem()   // takes the finished countdown off the lock screen
                flash = 1
                withAnimation(.easeOut(duration: 1.3)) { flash = 0 }
            }
            .onChange(of: now) { _, _ in
                guard store.draft == nil, let g = store.goal(id), g.isTicking(now) else { return }
                Feedback.beat(g.stage(now), intensity: g.intensity)
            }
        }
        .overlay { Color.white.opacity(flash).ignoresSafeArea().allowsHitTesting(false) }
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct CountdownView: View {
    @EnvironmentObject private var store: Store
    var goal: Goal
    var now: Date
    @State private var newWire = ""
    @FocusState private var wireFocused: Bool

    var body: some View {
        let stage = goal.stage(now), cool = store.coolUntil > now
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Button("All bombs") { store.path = [] }.buttonStyle(LinkButton())
                    Spacer()
                    Button("Edit") { store.draft = Draft(editing: goal) }.buttonStyle(LinkButton())
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(goal.name).font(.digits(32)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text(details(stage)).font(.subheadline.weight(.medium))
                }
                BombView(goal: goal, now: now, stage: stage).padding(.horizontal, 8)
                if !goal.why.isEmpty { Text("“\(goal.why)”").font(.body.weight(.semibold)) }
                pace
                if let next = goal.nextWire { nextButton(next) }
                if !goal.wires.isEmpty { wireList }
                if goal.wires.count < Goal.maxWires { addWire }
                Button("I finished this goal") { store.finish(goal.id) }.buttonStyle(OutlineButton())
            }
            .padding(.horizontal, 20).padding(.bottom, 80)
        }
        .scrollDismissesKeyboard(.interactively)
        .solidStatusBar(cool ? Stage.lit.color : stage.color)
        .foregroundStyle(Color.ink)
        .background((cool ? Stage.lit.color : stage.color).ignoresSafeArea().animation(.easeInOut(duration: 0.6), value: cool).animation(.easeInOut(duration: 0.6), value: stage))
    }

    private func details(_ stage: Stage) -> String {
        let scars = goal.scars > 0 ? " · \(goal.scars) \(goal.scars == 1 ? "scar" : "scars")" : ""
        return "\(stage.name) · \(goal.end.formatted(date: .abbreviated, time: .shortened))\(scars)"
    }

    private var pace: some View {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
            paceRow("Time gone", 1 - goal.fraction(now))
            if !goal.wires.isEmpty { paceRow("Wires cut", Double(goal.cutCount) / Double(goal.wires.count)) }
        }
        .font(.subheadline.weight(.medium))
    }
    private func paceRow(_ label: String, _ value: Double) -> some View {
        GridRow {
            Text(label)
            Bar(value: value, height: 10)
            Text("\(Int((value * 100).rounded()))%").bold().monospacedDigit().gridColumnAlignment(.trailing)
        }
    }

    private func nextButton(_ wire: Wire) -> some View {
        Button { store.cut(wire, in: goal.id) } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(goal.cutCount == goal.wires.count - 1 ? "Last wire. Cut it to defuse" : "Cut the next wire").font(.footnote.weight(.medium)).opacity(0.85)
                Text(wire.text).font(.title3.weight(.bold)).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(16)
        }
        .buttonStyle(BlockButton())
    }

    private var wireList: some View {
        VStack(spacing: 0) {
            ForEach(goal.wires) { wire in
                HStack(spacing: 10) {
                    WireGlyph(isCut: wire.isCut)
                    Text(wire.text).strikethrough(wire.isCut).opacity(wire.isCut ? 0.72 : 1).frame(maxWidth: .infinity, alignment: .leading)
                    if wire.isCut {
                        Button("Rejoin") { store.rejoin(wire, in: goal.id) }.buttonStyle(LinkButton()).accessibilityLabel("Rejoin \(wire.text)")
                    } else if wire.id != goal.nextWire?.id {
                        Button("Cut") { store.cut(wire, in: goal.id) }.buttonStyle(LinkButton()).accessibilityLabel("Cut \(wire.text)")
                    }
                }
                .frame(minHeight: 52)
                .overlay(alignment: .top) { Rectangle().fill(Color.ink.opacity(0.2)).frame(height: 2) }
            }
        }
    }

    private var addWire: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(goal.wires.isEmpty ? "What is the first step?" : "Add another wire").font(.subheadline.weight(.semibold))
            HStack(spacing: 8) {
                TextField("", text: $newWire).focused($wireFocused).submitLabel(.done).onSubmit(add).modifier(FieldStyle())
                    .accessibilityLabel(goal.wires.isEmpty ? "First step" : "Another wire")
                Button("Add", action: add).buttonStyle(BlockButton()).frame(width: 76)
            }
        }
    }
    private func add() {
        store.addWire(newWire, to: goal.id)
        newWire = ""; wireFocused = false
    }
}

struct TimeUpView: View {
    @EnvironmentObject private var store: Store
    var goal: Goal

    var body: some View {
        let open = goal.wires.filter { !$0.isCut }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Button("All bombs") { store.path = [] }.buttonStyle(LinkButton(color: .cream))
                Text("Time is up").font(.digits(60)).padding(.top, 40).accessibilityAddTraits(.isHeader)
                Text(open.isEmpty ? "\(goal.name) reached its deadline." : "\(goal.name) reached its deadline with \(open.count) \(open.count == 1 ? "wire" : "wires") still live.").font(.title3)
                ForEach(open) { w in HStack(spacing: 10) { WireGlyph(isCut: false); Text(w.text) } }
                Text("Did you finish?").font(.digits(32)).padding(.top, 8)
                Button("Yes, I finished") { store.finish(goal.id) }.buttonStyle(BlockButton(fill: .cream, text: .ink))
                Button("No, set a new deadline") { store.draft = Draft(rearming: goal) }.buttonStyle(OutlineButton(color: .cream))
                Button("No, let it go") { store.letGo(goal.id) }.buttonStyle(LinkButton(color: .cream))
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.bottom, 40)
        }
        .solidStatusBar(.ink)
        .foregroundStyle(Color.cream).background(Color.ink.ignoresSafeArea())
    }
}

struct DefusedView: View {
    @EnvironmentObject private var store: Store
    var goal: Goal

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                BombView(goal: goal, now: .now, stage: .lit, defused: true).padding(.top, 24)
                Text("Defused").font(.digits(60)).accessibilityAddTraits(.isHeader)
                Text(goal.spare.map { "\(goal.name) is done with \(spanText($0)) to spare." } ?? "\(goal.name) is done, after the deadline. It still counts.").font(.title3)
                Button("See what is still ticking") { store.path = [] }.buttonStyle(BlockButton())
                if !goal.finishedLate { Button("Not finished after all") { store.undoFinish(goal.id) }.buttonStyle(LinkButton()) }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.bottom, 40)
        }
        .solidStatusBar(.safe)
        .foregroundStyle(Color.ink).background(Color.safe.ignoresSafeArea())
    }
}

struct HistoryView: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        let past = store.goals.filter { $0.status != .live }.sorted { ($0.closedAt ?? .distantPast) > ($1.closedAt ?? .distantPast) }
        let won = past.filter { $0.status == .won }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("History").font(.digits(34)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("All bombs") { store.path = [] }.buttonStyle(LinkButton(color: .cream))
                }
                if past.isEmpty {
                    Text("Defused and detonated goals land here. Cut every wire on a bomb to add the first one.")
                } else {
                    Text("\(won) of \(past.count) defused")
                    ForEach(past) { g in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(g.name).font(.headline)
                            Text(summary(g)).font(.subheadline)
                            Button("Start it again") { store.draft = Draft(rearming: g) }.buttonStyle(LinkButton())
                        }
                        .foregroundStyle(Color.ink).padding(16).frame(maxWidth: .infinity, alignment: .leading)
                        .background(g.status == .won ? Color.safe : Stage.lit.color, in: .rect(cornerRadius: 16))
                    }
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 8)
        }
        .solidStatusBar(.ink)
        .foregroundStyle(Color.cream).background(Color.ink.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private func summary(_ g: Goal) -> String {
        let what = g.status == .lost ? "Detonated and let go" : g.spare.map { "Defused with \(spanText($0)) to spare" } ?? "Defused late"
        return g.scars > 0 ? "\(what), \(g.scars) \(g.scars == 1 ? "scar" : "scars")" : what
    }
}
