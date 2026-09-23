import Foundation
import Observation
import RevenueCat

enum PremiumState: Equatable {
    case loading
    case active
    case inactive
    case failed
    case unavailable
}

enum AIAccessDecision: Equatable {
    case allow
    case showPaywall
    case waitForSubscription
}

enum AIAccessPolicy {
    static func decision(
        premiumState: PremiumState,
        starterIsCompleted: Bool,
        isStartHere: Bool
    ) -> AIAccessDecision {
        if premiumState == .active { return .allow }
        if !starterIsCompleted, isStartHere { return .allow }

        switch premiumState {
        case .inactive:
            return .showPaywall
        case .loading, .failed:
            return .waitForSubscription
        case .unavailable:
            return .showPaywall
        case .active:
            return .allow
        }
    }
}

@MainActor
@Observable
final class SubscriptionAccess {
    static let entitlementIdentifier = RevenueCatConfiguration.entitlementIdentifier

    private(set) var premiumState: PremiumState = .loading
    private(set) var starterIsCompleted = false
    private(set) var customerInfo: CustomerInfo?
    private(set) var errorMessage: String?
    private(set) var isPaywallPresented = false

    private let starterStore: any StarterAccessStore
    private let isRevenueCatConfigured: Bool

    convenience init() {
        self.init(
            starterStore: KeychainStarterAccessStore(),
            isRevenueCatConfigured: true
        )
    }

    init(starterStore: any StarterAccessStore, isRevenueCatConfigured: Bool) {
        self.starterStore = starterStore
        self.isRevenueCatConfigured = isRevenueCatConfigured
        do {
            starterIsCompleted = try starterStore.isCompleted()
        } catch {
            errorMessage = error.localizedDescription
        }

        if !isRevenueCatConfigured {
            premiumState = .unavailable
        }
    }

    var hasPremium: Bool { premiumState == .active }

    func decision(isStartHere: Bool) -> AIAccessDecision {
        AIAccessPolicy.decision(
            premiumState: premiumState,
            starterIsCompleted: starterIsCompleted,
            isStartHere: isStartHere
        )
    }

    func resolvedDecision(isStartHere: Bool) async -> AIAccessDecision {
        let initialDecision = decision(isStartHere: isStartHere)
        guard initialDecision == .waitForSubscription else { return initialDecision }
        await refresh()
        return decision(isStartHere: isStartHere)
    }

    func presentPaywall() {
        guard isRevenueCatConfigured else {
            errorMessage = String(localized: "Subscriptions aren't available right now. Please try again later.")
            return
        }
        isPaywallPresented = true
    }

    func dismissPaywall() {
        isPaywallPresented = false
    }

    func markStarterCompleted() throws {
        try starterStore.markCompleted()
        starterIsCompleted = true
        errorMessage = nil
    }

    func refresh() async {
        guard isRevenueCatConfigured else {
            premiumState = .unavailable
            return
        }

        do {
            apply(try await Purchases.shared.customerInfo())
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            if customerInfo == nil { premiumState = .failed }
            errorMessage = String(localized: "Sovia couldn't verify your subscription. Check your connection and try again.")
        }
    }

    func observeCustomerInfo() async {
        guard isRevenueCatConfigured else { return }
        await refresh()
        for await info in Purchases.shared.customerInfoStream {
            apply(info)
        }
    }

    func apply(_ info: CustomerInfo) {
        customerInfo = info
        premiumState = info.entitlements.active[Self.entitlementIdentifier] == nil ? .inactive : .active
        errorMessage = nil
    }

    func restorePurchases() async -> RestoreResult {
        guard isRevenueCatConfigured else { return .failed }
        do {
            let info = try await Purchases.shared.restorePurchases()
            apply(info)
            return hasPremium ? .restored : .nothingToRestore
        } catch is CancellationError {
            return .cancelled
        } catch {
            return .failed
        }
    }

    func clearError() {
        errorMessage = nil
    }
}

enum RestoreResult {
    case restored
    case nothingToRestore
    case cancelled
    case failed
}

enum RevenueCatConfiguration {
    static let apiKey = "appl_rsJvJIVPDBeDLJeFsUpGBJQTWXi"
    static let entitlementIdentifier = "sovia_premium"
    static let annualProductIdentifier = "com.echoversa.sovia.premium.yearly"
}

#if DEBUG
extension SubscriptionAccess {
    static var preview: SubscriptionAccess {
        SubscriptionAccess(
            starterStore: InMemoryStarterAccessStore(),
            isRevenueCatConfigured: false
        )
    }
}
#endif
