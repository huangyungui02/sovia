import SwiftData
import SwiftUI

private struct MemoryDay: Identifiable {
    let date: Date
    let entries: [MemoryEntry]

    var id: Date { date }

    var title: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.timeStyle = .none
        formatter.doesRelativeDateFormatting = true
        return formatter.string(from: date)
    }

    static func grouped(_ entries: [MemoryEntry]) -> [MemoryDay] {
        let calendar = Calendar.current
        return Dictionary(grouping: entries) { calendar.startOfDay(for: $0.date) }
            .map { MemoryDay(date: $0.key, entries: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.date > $1.date }
    }
}

struct MemoryView: View {
    @Query(sort: \MemoryEntry.date, order: .reverse) private var entries: [MemoryEntry]
    @State private var query = ""

    private var visibleEntries: [MemoryEntry] {
        let searchTerm = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !searchTerm.isEmpty else { return entries }
        return entries.filter {
            $0.title.localizedCaseInsensitiveContains(searchTerm)
                || $0.summary.localizedCaseInsensitiveContains(searchTerm)
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if entries.isEmpty {
                    emptyState(title: "No memories yet", detail: "Your saved memories will appear here.")
                } else {
                    if visibleEntries.isEmpty {
                        emptyState(title: "No matching memories", detail: "Try a different keyword.")
                    }

                    ForEach(MemoryDay.grouped(visibleEntries)) { day in
                        Section {
                            ForEach(day.entries) { entry in
                                NavigationLink {
                                    MemoryDetailView(entry: entry)
                                } label: {
                                    MemoryRow(entry: entry)
                                }
                                .buttonStyle(.plain)
                                .padding(.bottom, 12)
                            }
                        } header: {
                            Text(day.title)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                                .padding(.top, 28)
                                .padding(.bottom, 12)
                                .accessibilityAddTraits(.isHeader)
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 96)
        }
        .navigationTitle("Memory")
        .navigationBarTitleDisplayMode(.large)
        .searchable(text: $query, placement: .toolbar, prompt: "Search your memories")
        .searchToolbarBehavior(.minimize)
        .scrollDismissesKeyboard(.interactively)
    }

    private func emptyState(title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(.title3, design: .serif).weight(.medium))
            Text(detail)
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 48)
    }


}

private struct MemoryRow: View {
    let entry: MemoryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(entry.title)
                .font(.system(.body, design: .serif).weight(.medium))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if !entry.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(entry.summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(4)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemFill).opacity(0.5), in: RoundedRectangle(cornerRadius: 20))
        .contentShape(RoundedRectangle(cornerRadius: 20))
    }
}

struct MemoryDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let entry: MemoryEntry
    @State private var entryToEdit: MemoryEntry?
    @State private var showDeleteConfirmation = false
    @State private var showDeleteError = false
    @State private var deleteError = ""
    @ScaledMetric(relativeTo: .body) private var summaryFontSize = 19

    var body: some View {
        let conversation = entry.conversation
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                VStack(alignment: .leading, spacing: 18) {
                    Text(entry.title)
                        .font(.system(.title, design: .serif).weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)

                    Text(entry.date.formatted(date: .long, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(entry.summary)
                    .font(.system(size: summaryFontSize, weight: .medium))
                    .lineSpacing(8)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Divider()

                VStack(alignment: .leading, spacing: 32) {
                    if conversation.isEmpty {
                        Text("No conversation details were saved.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(conversation.enumerated()), id: \.offset) { index, turn in
                            VStack(alignment: .leading, spacing: 32) {
                                if let userMessage = turn.userMessage,
                                   index > 0 || !entry.category.isTaskConversation {
                                    ReflectionMessageView(content: userMessage, isUser: true)
                                }
                                ReflectionMessageView(content: turn.coachResponse, isUser: false)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 40)
        }
        .navigationTitle("Memory")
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
        do {
            try entry.deleteClearingActionOrigins(in: modelContext)
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            deleteError = error.localizedDescription
            showDeleteError = true
        }
    }

}

private struct ReflectionMessageView: View {
    let content: String
    let isUser: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isUser ? LocalizedStringKey("You") : LocalizedStringKey("Sovia"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            Text(formattedContent)
                .font(.body)
                .lineSpacing(5)
                .foregroundStyle(isUser ? .secondary : .primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var formattedContent: AttributedString {
        let trimmedContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if isUser { return AttributedString(trimmedContent) }
        return (
            try? AttributedString(
                markdown: trimmedContent,
                options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            )
        ) ?? AttributedString(trimmedContent)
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
