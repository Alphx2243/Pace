import SwiftUI

@main struct PaceApp: App {
    @StateObject private var store: PaceStore
    init() {
        let repository: FinanceRepository
        do { repository = try FinanceRepository() }
        catch { fatalError("Unable to open local data store: \(error)") }
        if ProcessInfo.processInfo.arguments.contains("-ui-testing-reset") { try? repository.reset() }
        let paceStore = PaceStore(repository: repository)
        if ProcessInfo.processInfo.arguments.contains("-ui-testing-reset") { paceStore.setAppearance(0) }
        if ProcessInfo.processInfo.arguments.contains("-ui-testing-dark") { paceStore.setAppearance(2) }
        _store = StateObject(wrappedValue: paceStore)
    }
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
                .preferredColorScheme(store.appearance == 1 ? .light : store.appearance == 2 ? .dark : nil)
                .alert("Pace needs attention", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
                    Button("OK") { store.errorMessage = nil }
                } message: { Text(store.errorMessage ?? "") }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: PaceStore
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Group {
            if store.profile == nil { OnboardingView() }
            else {
                TabView {
                    DashboardView().tabItem { Label("Today", systemImage: "circle.dotted.circle") }.accessibilityIdentifier("dashboardTab")
                    CashflowView().tabItem { Label("River", systemImage: "point.topleft.down.curvedto.point.bottomright.up") }.accessibilityIdentifier("cashflowTab")
                    TransactionsView().tabItem { Label("Activity", systemImage: "list.bullet") }.accessibilityIdentifier("transactionsTab")
                    InsightsView().tabItem { Label("Insights", systemImage: "chart.bar.xaxis") }.accessibilityIdentifier("insightsTab")
                    SettingsView().tabItem { Label("Settings", systemImage: "gearshape") }.accessibilityIdentifier("settingsTab")
                }.tint(scheme == .dark ? PaceStyle.lime : PaceStyle.ink)
            }
        }
    }
}
