import SwiftUI

struct FieldStyle: ViewModifier {
    @FocusState private var focused: Bool
    func body(content: Content) -> some View {
        content.focused($focused).padding(.horizontal, 12).frame(minHeight: 50)
            .foregroundStyle(Color.ink)
            .background(Color(hex: 0xFFFAF2), in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.ink.opacity(0.33), lineWidth: 2))
            .contentShape(.rect)
            .onTapGesture { focused = true }   // the padding counts as part of the field
    }
}

struct GoalForm: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State var draft: Draft
    @State private var error: String?
    @State private var confirmDelete = false

    var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Text(draft.isEdit ? "Edit bomb" : draft.isRearm ? "Re-arm it" : "New bomb").font(.digits(34)).accessibilityAddTraits(.isHeader)
                        Spacer()
                        Button("Cancel") { dismiss() }.buttonStyle(LinkButton())
                    }
                    if draft.goalID == nil && store.goals.active.count >= 3 {
                        Text("You already have \(store.goals.active.count) live goals. More than 3 tends to become background noise.").font(.subheadline)
                    }
                    field("What do you want?") { TextField("", text: $draft.name).modifier(FieldStyle()).accessibilityLabel("What do you want?") }
                    deadline
                    if store.deadlineMoved(draft) {
                        field("Why are you moving the deadline? This leaves a scar.") {
                            TextField("", text: $draft.reason).modifier(FieldStyle()).accessibilityLabel("Reason for moving the deadline")
                        }
                    }
                    field("Why does it matter?") { TextField("", text: $draft.why).modifier(FieldStyle()).accessibilityLabel("Why does it matter?") }
                    wires
                    intensity
                    if let error { Text(error).font(.callout.weight(.bold)).foregroundStyle(Color(hex: 0xA3140A)) }
                    actions
                }
                .padding(.horizontal, 20).padding(.vertical, 8)
            }
            .scrollDismissesKeyboard(.interactively)
        .solidStatusBar(.paper)
        .foregroundStyle(Color.ink).tint(.ink)
        .background(Color.paper.ignoresSafeArea())
        .preferredColorScheme(.light)
        .onChange(of: draft.name) { error = nil }
        .onChange(of: draft.end) { error = nil }
        .onChange(of: draft.reason) { error = nil }
    }

    private func field<V: View>(_ label: String, @ViewBuilder _ content: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.subheadline.weight(.semibold))
            content()
        }
    }

    private var deadline: some View {
        field("By when?") {
            DatePicker("Deadline", selection: $draft.end, displayedComponents: [.date, .hourAndMinute]).labelsHidden()
            HStack(spacing: 8) {
                ForEach([(7, "1 week"), (30, "30 days"), (90, "90 days"), (365, "1 year")], id: \.0) { days, label in
                    Button { draft.end = Draft.preset(days: days) } label: {
                        Text(label).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.ink, lineWidth: 2)).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var wires: some View {
        field("Wires: the steps that finish it") {
            ForEach($draft.wires) { $wire in
                let n = (draft.wires.firstIndex { $0.id == wire.id } ?? 0) + 1
                TextField("", text: $wire.text, prompt: Text("Step \(n)").foregroundStyle(Color.ink.opacity(0.5)))
                    .modifier(FieldStyle()).accessibilityLabel("Step \(n)")
            }
            if draft.wires.count < Goal.maxWires {
                Button("Add a step") { draft.wires.append(Wire(text: "")) }.buttonStyle(LinkButton())
            }
        }
    }

    private var intensity: some View {
        field("How hard should it push?") {
            HStack(spacing: 0) {
                ForEach(Intensity.allCases) { level in
                    let on = draft.intensity == level
                    Button { draft.intensity = level } label: {
                        Text(level.name).font(.callout.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(on ? Color.cream : .ink)
                            .background(on ? Color.ink : .clear, in: .rect(cornerRadius: 9)).contentShape(.rect)
                    }
                    .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(3).overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.ink, lineWidth: 2))
            Text(draft.intensity.explanation).font(.footnote)
        }
    }

    @ViewBuilder private var actions: some View {
        let submit = {
            error = store.problem(with: draft)
            if error == nil { store.submit(draft) }
        }
        if draft.isEdit {
            Button("Save changes", action: submit).buttonStyle(BlockButton())
            Button("Delete this goal") { confirmDelete = true }.buttonStyle(LinkButton()).frame(maxWidth: .infinity)
                .confirmationDialog("Delete this goal?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Delete goal", role: .destructive) {
                        if let id = draft.goalID { dismiss(); store.delete(id) }
                    }
                }
        } else {
            HoldToArm(action: submit)
            Text("Hold for 2 seconds. The clock starts right away.").font(.footnote).frame(maxWidth: .infinity)
        }
    }
}

struct HoldToArm: View {
    var action: () -> Void
    @State private var progress = 0.0

    var body: some View {
        Text("Hold to arm").font(.title3.weight(.bold)).foregroundStyle(Color.cream)
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(alignment: .leading) {
                GeometryReader { g in Color.fire.frame(width: g.size.width * progress) }
            }
            .background(Color.ink)
            .clipShape(.rect(cornerRadius: 16)).contentShape(.rect)
            .onLongPressGesture(minimumDuration: 2, maximumDistance: 60) {
                progress = 0
                action()
            } onPressingChanged: { pressing in
                withAnimation(pressing ? .linear(duration: 2) : .easeOut(duration: 0.2)) { progress = pressing ? 1 : 0 }
            }
            .accessibilityElement().accessibilityLabel("Arm").accessibilityAddTraits(.isButton)
            .accessibilityHint("Starts the clock").accessibilityAction(.default, action)
    }
}
