import SwiftData
import SwiftUI
import RevenueCat
import RevenueCatUI

enum AppTab: Hashable {
    case home
    case actions
    case memory
    case profile
}

struct AppRootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(SubscriptionAccess.self) private var subscriptionAccess
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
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
        .sheet(isPresented: paywallBinding) {
            PaywallView(displayCloseButton: true)
                .onPurchaseCompleted(handleCompletedPurchase)
                .onRestoreCompleted(handleCompletedPurchase)
        }
        .alert("Subscription unavailable", isPresented: subscriptionErrorBinding) {
            Button("Try Again") {
                subscriptionAccess.clearError()
                Task { await subscriptionAccess.refresh(reportError: true) }
            }
            Button("Cancel", role: .cancel) {
                subscriptionAccess.clearError()
            }
        } message: {
            Text(subscriptionAccess.errorMessage ?? "")
        }
        .task {
            await subscriptionAccess.observeCustomerInfo()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await subscriptionAccess.refresh() }
        }
    }

    private var paywallBinding: Binding<Bool> {
        Binding(
            get: { subscriptionAccess.isPaywallPresented },
            set: { if !$0 { subscriptionAccess.dismissPaywall() } }
        )
    }

    private var subscriptionErrorBinding: Binding<Bool> {
        Binding(
            get: { subscriptionAccess.errorMessage != nil },
            set: { if !$0 { subscriptionAccess.clearError() } }
        )
    }

    private func handleCompletedPurchase(_ customerInfo: CustomerInfo) {
        subscriptionAccess.apply(customerInfo)
        if subscriptionAccess.hasPremium {
            subscriptionAccess.dismissPaywall()
        }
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
        .environment(SubscriptionAccess(
            starterStore: InMemoryStarterAccessStore(),
            isRevenueCatConfigured: false
        ))
        .modelContainer(PreviewData.makeModelContainer())
}
#endif
