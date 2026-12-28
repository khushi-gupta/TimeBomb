import SwiftUI
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    @AppStorage("sound") private var sound = false
    @AppStorage("quietOn") private var quietOn = true
    @AppStorage("quietStart") private var quietStart = 22 * 60
    @AppStorage("quietEnd") private var quietEnd = 8 * 60
    @State private var alertsOff = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Ticking sound", isOn: $sound)
                } footer: { Text("Plays while a countdown is open, from the halfway point. The silent switch still mutes it.") }
                Section {
                    Toggle("Quiet hours", isOn: $quietOn)
                    if quietOn {
                        DatePicker("From", selection: time($quietStart), displayedComponents: .hourAndMinute)
                        DatePicker("Until", selection: time($quietEnd), displayedComponents: .hourAndMinute)
                    }
                } header: { Text("Alerts") } footer: { Text("Alerts that would land in quiet hours move to just outside them.") }
                if alertsOff {
                    Section { Button("Turn on alerts in iPhone Settings") { if let u = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(u) } } }
                }
                Section { NavigationLink("How to add the widget") { WidgetSteps().navigationTitle("Add the widget") } }
            }
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(Stage.hot.color)
        .preferredColorScheme(.dark)
        .task(id: phase) {
            alertsOff = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
        }
        .onChange(of: [quietOn ? 1 : 0, quietStart, quietEnd]) { store.syncSystem() }
    }

    private func time(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding {
            Calendar.gregorianLocal.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0, of: .now) ?? .now
        } set: {
            let c = Calendar.gregorianLocal.dateComponents([.hour, .minute], from: $0)
            minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }
    }
}

struct WidgetSteps: View {
    var body: some View {
        List {
            Text("1. Touch and hold an empty spot on your home screen.")
            Text("2. Tap Edit, then Add Widget.")
            Text("3. Search for Time Bomb and pick a size.")
            Text("For the lock screen: unlock the phone but stay on the lock screen, then touch and hold it. Tap Customize, then Add Widgets, and pick Time Bomb.")
            Text("To show a different goal, touch and hold the widget and tap Edit Widget.")
        }
    }
}

struct WidgetHelp: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            WidgetSteps().navigationTitle("Keep it in sight")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(Stage.hot.color)
        .presentationDetents([.medium, .large])
    }
}
