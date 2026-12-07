//
//  SoviaApp.swift
//  Sovia
//
//  Created by Bruce Huang on 2026/9/11.
//

import SwiftUI
import SwiftData
import RevenueCat

@main
struct SoviaApp: App {
    @State private var subscriptionAccess: SubscriptionAccess

    init() {
        #if DEBUG
        Purchases.logLevel = .debug
        #endif
        Purchases.configure(withAPIKey: RevenueCatConfiguration.apiKey)
        _subscriptionAccess = State(initialValue: SubscriptionAccess())
    }

    private let sharedModelContainer: ModelContainer = {
        let schema = Schema([ActionItem.self, MemoryEntry.self, Review.self,
                             ReflectionProfile.self, MentorPreferences.self, SoviaTask.self])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .environment(subscriptionAccess)
        }
        .modelContainer(sharedModelContainer)
    }
}
