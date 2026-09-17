//
//  SoviaApp.swift
//  Sovia
//
//  Created by Bruce Huang on 2026/9/11.
//

import SwiftUI
import SwiftData

@main
struct SoviaApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            ActionItem.self,
            MemoryEntry.self,
            ReflectionProfile.self,
            DailyReflection.self,
        ])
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
        }
        .modelContainer(sharedModelContainer)
    }
}
