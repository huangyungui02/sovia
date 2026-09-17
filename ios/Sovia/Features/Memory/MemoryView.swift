import SwiftData
import SwiftUI

private extension MemoryCategory {
    var title: LocalizedStringKey {
        switch self {
        case .selfReflection: "Self"
        case .insight: "Insight"
        case .connection: "Connection"
        }
    }
}

private enum MemoryFilter: Hashable {
    case all
    case dailyReflection
    case category(MemoryCategory)
}

struct MemoryView: View {
    @Query(sort: \MemoryEntry.date, order: .reverse) private var entries: [MemoryEntry]
    @State private var showSearch = false
    @State private var selectedFilter: MemoryFilter = .all

    private var visibleEntries: [MemoryEntry] {
        switch selectedFilter {
        case .all: return entries
        case .dailyReflection: return entries.filter(\.isDailyReflection)
        case .category(let category): return entries.filter { $0.category == category }
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if entries.isEmpty {
                    emptyState(title: "No memories yet", detail: "Your reflections will appear here.")
                } else {
                    filters
                        .padding(.bottom, 12)

                    if visibleEntries.isEmpty {
                        emptyState(title: "No memories in this category", detail: nil)
                    }

                    ForEach(visibleEntries) { entry in
                        NavigationLink {
                            MemoryDetailView(entry: entry)
                        } label: {
                            MemoryRow(entry: entry)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 96)
        }
        .navigationTitle("Memory")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: { showSearch = true }) {
                    Label("Search memory", systemImage: "magnifyingglass")
                }
            }
        }
        .sheet(isPresented: $showSearch) { MemorySearchView() }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterButton(title: "All", filter: .all)
                filterButton(title: "Daily Reflection", filter: .dailyReflection)
                ForEach(MemoryCategory.allCases) { category in
                    filterButton(title: category.title, filter: .category(category))
                }
            }
        }
    }

    private func emptyState(title: LocalizedStringKey, detail: LocalizedStringKey?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(.title3, design: .serif).weight(.medium))
            if let detail {
                Text(detail)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 48)
    }

    private func filterButton(title: LocalizedStringKey, filter: MemoryFilter) -> some View {
        Button { withAnimation { selectedFilter = filter } } label: {
            Text(title)
                .font(.caption)
                .foregroundStyle(selectedFilter == filter ? Color(.systemBackground) : Color.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(selectedFilter == filter ? Color.primary : Color(.secondarySystemFill), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct MemoryRow: View {
    let entry: MemoryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Spacer(minLength: 8)

                Text(entry.isDailyReflection ? "Daily Reflection" : entry.category.title)
                    .lineLimit(1)
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            Text(entry.title)
                .font(.system(.body, design: .serif).weight(.medium))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 25)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) {
            Color(.separator)
                .opacity(0.5)
                .frame(height: 0.5)
        }
        .contentShape(Rectangle())
    }
}

private struct MemoryDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let entry: MemoryEntry
    @State private var entryToEdit: MemoryEntry?
    @State private var showDeleteConfirmation = false
    @State private var showDeleteError = false
    @State private var deleteError = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                VStack(alignment: .leading, spacing: 18) {
                    Text(entry.date.formatted(date: .long, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text(entry.title)
                        .font(.system(.title, design: .serif).weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Summary")
                        .font(.headline)
                    Text(entry.summary)
                        .font(.body)
                        .lineSpacing(6)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                .background(Color(.systemGray5), in: RoundedRectangle(cornerRadius: 20))

                Divider()

                detailSection("Dialogue") {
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
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 40)
        }
        .navigationTitle("Dialogue")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit", systemImage: "pencil") {
                        entryToEdit = entry
                    }
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        showDeleteConfirmation = true
                    }
                } label: {
                    Label("Memory actions", systemImage: "ellipsis")
                }
            }
        }
        .sheet(item: $entryToEdit) { selectedEntry in
            EditMemoryView(entry: selectedEntry)
        }
        .confirmationDialog("Delete this memory?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { deleteMemory() }
        }
        .alert("Couldn't delete memory", isPresented: $showDeleteError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deleteError)
        }
    }

    private func deleteMemory() {
        modelContext.delete(entry)
        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            deleteError = error.localizedDescription
            showDeleteError = true
        }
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
        .frame(maxWidth: .infinity, alignment: .leading)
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
                .foregroundStyle(.secondary)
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
    @Query(sort: \MemoryEntry.date, order: .reverse) private var entries: [MemoryEntry]
    @State private var query = ""

    private var results: [MemoryEntry] {
        guard !query.isEmpty else { return entries }
        return entries.filter { $0.title.localizedCaseInsensitiveContains(query) || $0.summary.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            List(results) { entry in
                NavigationLink {
                    MemoryDetailView(entry: entry)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.title)
                            .font(.body)
                        Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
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
