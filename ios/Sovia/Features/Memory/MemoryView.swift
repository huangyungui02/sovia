import SwiftData
import SwiftUI

private enum MemoryCategory: String, CaseIterable, Identifiable {
    case insights = "Insights"
    case decisions = "Decisions"
    case turningPoints = "Turning Points"

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .insights: "Insights"
        case .decisions: "Decisions"
        case .turningPoints: "Turning Points"
        }
    }
}

struct MemoryView: View {
    @Query(sort: \MemoryEntry.date, order: .reverse) private var entries: [MemoryEntry]
    @State private var category: MemoryCategory = .insights
    @State private var showSearch = false

    private var filtered: [MemoryEntry] { entries.filter { $0.category == category.rawValue } }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                filters.padding(.bottom, 18)
                if filtered.isEmpty {
                    ContentUnavailableView("No memories yet", systemImage: "book.closed", description: Text("Reflections in this category will appear here."))
                        .padding(.top, 80)
                } else {
                    ForEach(filtered) { entry in
                        NavigationLink {
                            MemoryDetailView(entry: entry)
                        } label: {
                            MemoryRow(entry: entry)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 24)
        }
        .navigationTitle("Memory")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: { showSearch = true }) {
                    Label("Search memory", systemImage: "magnifyingglass")
                }
            }
        }
        .sheet(isPresented: $showSearch) { MemorySearchView(entries: entries) }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(MemoryCategory.allCases) { value in
                    Button { withAnimation { category = value } } label: {
                        Text(value.title)
                            .font(.caption)
                            .foregroundStyle(category == value ? Color.white : .primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(category == value ? Color.black : Color(.secondarySystemFill), in: Capsule())
                    }
                        .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct MemoryRow: View {
    let entry: MemoryEntry

    var body: some View {
        HStack(spacing: 14) {
            MountainArtwork(palette: entry.artwork)
                .frame(width: 116, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            Text(entry.title)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct MemoryDetailView: View {
    let entry: MemoryEntry

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                MountainArtwork(palette: entry.artwork)
                    .frame(height: 190)
                    .clipShape(RoundedRectangle(cornerRadius: 18))

                VStack(alignment: .leading, spacing: 8) {
                    Text(entry.date.formatted(date: .long, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(entry.title)
                        .font(.title2.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }

                detailSection("Summary") {
                    Text(entry.detail)
                        .font(.body)
                        .lineSpacing(5)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                detailSection("Reflection") {
                    if entry.conversation.isEmpty {
                        Text("No conversation details were saved for this reflection.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    } else {
                        VStack(alignment: .leading, spacing: 24) {
                            ForEach(Array(entry.conversation.enumerated()), id: \.offset) { _, turn in
                                ReflectionTurnView(turn: turn)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .navigationTitle("Reflection")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func detailSection<Content: View>(
        _ title: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            content()
        }
    }
}

private struct ReflectionTurnView: View {
    let turn: ReflectionTurn

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            message(label: "You", content: AttributedString(turn.userMessage), secondary: true)
            message(label: "Sovia", content: formattedResponse, secondary: false)
        }
    }

    private var formattedResponse: AttributedString {
        (
            try? AttributedString(
                markdown: turn.coachResponse,
                options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            )
        ) ?? AttributedString(turn.coachResponse)
    }

    private func message(
        label: LocalizedStringKey,
        content: AttributedString,
        secondary: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
            Text(content)
                .font(.body)
                .lineSpacing(5)
                .foregroundStyle(secondary ? .secondary : .primary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }
}

private struct MemorySearchView: View {
    @Environment(\.dismiss) private var dismiss
    let entries: [MemoryEntry]
    @State private var query = ""

    private var results: [MemoryEntry] {
        guard !query.isEmpty else { return entries }
        return entries.filter { $0.title.localizedCaseInsensitiveContains(query) || $0.detail.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            List(results) { entry in
                NavigationLink {
                    MemoryDetailView(entry: entry)
                } label: {
                    Text(entry.title)
                        .font(.body)
                }
            }
            .searchable(text: $query, prompt: "Search your reflections")
            .navigationTitle("Search Memory")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

#if DEBUG
#Preview("Memory") {
    NavigationStack {
        MemoryView()
    }
    .modelContainer(PreviewData.makeModelContainer())
}

#Preview("Memory Empty") {
    NavigationStack {
        MemoryView()
    }
    .modelContainer(for: MemoryEntry.self, inMemory: true)
}
#endif
