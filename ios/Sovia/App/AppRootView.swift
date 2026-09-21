import SwiftData
import SwiftUI

enum AppTab: Hashable {
    case home
    case actions
    case memory
    case profile
}

struct AppRootView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("hasCompletedSelfReflectionOnboarding") private var hasCompletedOnboarding = false
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system.rawValue
    @State private var selection: AppTab = .home

    var body: some View {
        Group {
            if hasCompletedOnboarding {
                mainTabs
                    .task { prepareSoviaTasks() }
            } else {
                OnboardingView {
                    hasCompletedOnboarding = true
                }
            }
        }
        .tint(.primary)
        .preferredColorScheme(AppAppearance(rawValue: appearance)?.colorScheme)
    }

    private func prepareSoviaTasks() {
        guard let tasks = try? modelContext.fetch(FetchDescriptor<SoviaTask>()) else { return }
        tasks.filter { !$0.hasSupportedCadence }.forEach(modelContext.delete)
        if tasks.allSatisfy({ !$0.hasSupportedCadence }) {
            SoviaTask.onboardingTasks().forEach(modelContext.insert)
        }
        try? modelContext.save()
    }

    private var mainTabs: some View {
        TabView(selection: $selection) {
            Tab(value: AppTab.home) {
                NavigationStack { HomeView() }
            } label: {
                Label("Home", systemImage: "house")
                    .environment(\.symbolVariants, .none)
            }

            Tab(value: AppTab.actions) {
                NavigationStack { ActionsView() }
            } label: {
                Label("Actions", systemImage: "checkmark.circle")
                    .environment(\.symbolVariants, .none)
            }

            Tab(value: AppTab.memory) {
                NavigationStack { MemoryView() }
            } label: {
                Label("Memory", systemImage: "book.closed")
                    .environment(\.symbolVariants, .none)
            }

            Tab(value: AppTab.profile) {
                NavigationStack { ProfileView() }
            } label: {
                Label("Me", systemImage: "person")
                    .environment(\.symbolVariants, .none)
            }
        }
    }
}

#if DEBUG
#Preview {
    AppRootView()
        .modelContainer(PreviewData.makeModelContainer())
}
#endif
