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
    @Query private var actions: [ActionItem]
    @Query private var memories: [MemoryEntry]
    @Query private var profiles: [ReflectionProfile]
    @State private var selection: AppTab = .home

    var body: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "house", value: .home) {
                NavigationStack { HomeView() }
            }

            Tab("Actions", systemImage: "checkmark.circle", value: .actions) {
                NavigationStack { ActionsView() }
            }

            Tab("Memory", systemImage: "book.closed", value: .memory) {
                NavigationStack { MemoryView() }
            }

            Tab("Me", systemImage: "person", value: .profile) {
                NavigationStack { ProfileView() }
            }
        }
        .tint(.black)
        .task { seedPreviewDataIfNeeded() }
    }

    private func seedPreviewDataIfNeeded() {
        if actions.isEmpty {
            ActionItem.samples.forEach(modelContext.insert)
        }
        if memories.isEmpty {
            MemoryEntry.samples.forEach(modelContext.insert)
        }
        if profiles.isEmpty {
            modelContext.insert(ReflectionProfile.sample)
        }
        try? modelContext.save()
    }
}

#Preview {
    AppRootView()
        .modelContainer(
            for: [ActionItem.self, MemoryEntry.self, ReflectionProfile.self],
            inMemory: true
        )
}
