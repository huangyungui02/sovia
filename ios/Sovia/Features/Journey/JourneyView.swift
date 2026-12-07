import SwiftData
import SwiftUI

struct JourneyView: View {
    @State private var section: Section
    @State private var query = ""
    @State private var showsSearch = false

    private enum Section: String, CaseIterable {
        case memories = "Memories"
        case reviews = "Reviews"

        var searchPrompt: LocalizedStringKey {
            switch self {
            case .memories: "Search your memories"
            case .reviews: "Search your reviews"
            }
        }
    }

    init(showReviews: Bool = false) {
        _section = State(initialValue: showReviews ? .reviews : .memories)
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Journey")
                .navigationBarTitleDisplayMode(.inline)
        }
        .searchable(text: $query, isPresented: $showsSearch,
                    placement: .toolbar, prompt: section.searchPrompt)
        .searchToolbarBehavior(.minimize)
        .toolbar {
            DefaultToolbarItem(kind: .search, placement: .topBarTrailing)
        }
        .onChange(of: showsSearch) { _, isShown in
            if !isShown { query = "" }
        }
        .onChange(of: section) { _, _ in
            showsSearch = false
            query = ""
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            Picker("Journey section", selection: $section) {
                ForEach(Section.allCases, id: \.self) { section in
                    Text(LocalizedStringKey(section.rawValue)).tag(section)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 24)
            .padding(.top, 8)

            switch section {
            case .memories: MemoryView(query: query)
            case .reviews: ReviewView(query: query)
            }
        }
    }
}

#if DEBUG
#Preview("Journey · Memories") {
    JourneyView()
        .modelContainer(PreviewData.makeModelContainer())
}

#Preview("Journey · Weekly reviews") {
    let fixture = PreviewData.makeReviewPreview(kind: .weekly)
    JourneyView(showReviews: true)
        .modelContainer(fixture.container)
}

#Preview("Journey · Monthly reviews") {
    let fixture = PreviewData.makeReviewPreview(kind: .monthly)
    JourneyView(showReviews: true)
        .modelContainer(fixture.container)
}

#Preview("Journey · Yearly reviews") {
    let fixture = PreviewData.makeReviewPreview(kind: .yearly)
    JourneyView(showReviews: true)
        .modelContainer(fixture.container)
}
#endif
