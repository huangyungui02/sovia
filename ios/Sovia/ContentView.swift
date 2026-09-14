//
//  ContentView.swift
//  Sovia
//
//  Created by Bruce Huang on 2026/9/11.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    var body: some View {
        AppRootView()
    }
}

#Preview {
    ContentView()
        .modelContainer(
            for: [ActionItem.self, MemoryEntry.self, ReflectionProfile.self],
            inMemory: true
        )
}
