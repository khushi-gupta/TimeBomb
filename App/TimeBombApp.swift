import SwiftUI
import UserNotifications

@main
struct TimeBombApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase
    private let taps = NotificationTaps()

    init() { UNUserNotificationCenter.current().delegate = taps }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .onOpenURL(perform: store.open)
                .onAppear { taps.open = { store.open($0) } }
                .onChange(of: phase, initial: true) { _, new in
                    if new == .active { store.syncSystem() }
                }
                .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
                    store.objectWillChange.send()   // deadlines follow the local clock
                    store.syncSystem()
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        NavigationStack(path: $store.path) {
            BombListView()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .goal(let id): GoalScreen(id: id)
                    case .history: HistoryView()
                    }
                }
        }
        .tint(.ink)
        .overlay(alignment: .bottom) { ToastView() }
        .fullScreenCover(item: $store.draft) { GoalForm(draft: $0) }
        .sheet(isPresented: $store.showWidgetHelp) { WidgetHelp() }
        .preferredColorScheme(scheme)
    }

    private var scheme: ColorScheme {
        guard store.draft == nil, case .goal(let id)? = store.path.last, let g = store.goal(id), !g.isUp(.now) else {
            return store.draft == nil ? .dark : .light
        }
        return .light
    }
}

struct ToastView: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        ZStack {
            if let toast = store.toast {
                HStack {
                    Text(toast.message).font(.callout.weight(.medium)).frame(maxWidth: .infinity, alignment: .leading)
                    if let undo = toast.undo {
                        Button("Undo") { store.toast = nil; undo() }.font(.callout.weight(.bold)).underline().frame(minWidth: 52, minHeight: 44)
                    }
                }
                .padding(.leading, 16).padding(.trailing, 10).frame(minHeight: 52)
                .foregroundStyle(Color.ink)
                .background(Color.cream, in: .rect(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.ink, lineWidth: 2))
                .padding(.horizontal, 14).padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: toast.id) {
                    AccessibilityNotification.Announcement(toast.message).post()
                    do { try await Task.sleep(for: .seconds(5)); store.toast = nil } catch {}
                }
            }
        }
        .animation(.easeOut(duration: 0.2), value: store.toast?.id)
    }
}

// MARK: Shared styles

extension View {
    /// Keeps scrolled content from showing through behind the clock and battery.
    func solidStatusBar(_ color: Color) -> some View {
        safeAreaInset(edge: .top, spacing: 0) { color.frame(height: 0).background(color.ignoresSafeArea(edges: .top)) }
    }
}

struct BlockButton: ButtonStyle {
    var fill = Color.ink
    var text = Color.cream
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold)).foregroundStyle(text)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(fill, in: .rect(cornerRadius: 16))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct OutlineButton: ButtonStyle {
    var color = Color.ink
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold)).foregroundStyle(color)
            .frame(maxWidth: .infinity, minHeight: 50)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(color, lineWidth: 2))
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct LinkButton: ButtonStyle {
    var color = Color.ink
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.semibold)).underline().foregroundStyle(color)
            .frame(minWidth: 44, minHeight: 44).contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct WireGlyph: View {
    var isCut: Bool
    var body: some View {
        Path { p in
            if isCut {
                p.move(to: .init(x: 2, y: 7)); p.addLine(to: .init(x: 11, y: 7))
                p.move(to: .init(x: 20, y: 7)); p.addLine(to: .init(x: 31, y: 2))
            } else {
                p.move(to: .init(x: 2, y: 7))
                p.addCurve(to: .init(x: 32, y: 7), control1: .init(x: 10, y: 0), control2: .init(x: 22, y: 14))
            }
        }
        .stroke(style: StrokeStyle(lineWidth: 4, lineCap: .round))
        .frame(width: 34, height: 14)
        .accessibilityHidden(true)
    }
}

/// Whole seconds, so the clock turns over exactly when a second of the deadline does.
var wholeSecond: Date { Date(timeIntervalSinceReferenceDate: Date.now.timeIntervalSinceReferenceDate.rounded(.down)) }
