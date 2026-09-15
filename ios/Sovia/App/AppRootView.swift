import SwiftData
import SwiftUI

enum AppTab: Hashable {
    case home
    case actions
    case memory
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
