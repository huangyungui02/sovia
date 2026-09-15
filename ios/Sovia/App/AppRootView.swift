import SwiftData
import SwiftUI

enum AppTab: Hashable {
    case home
    case actions
    case memory
    case profile
}

struct AppRootView: View {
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

            Tab("Me", systemImage: "person.fill", value: .profile) {
                NavigationStack { ProfileView() }
            }
        }
        .tint(.black)
    }
}

#if DEBUG
#Preview {
    AppRootView()
        .modelContainer(PreviewData.makeModelContainer())
}
#endif
