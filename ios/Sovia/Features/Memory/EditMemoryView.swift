import SwiftData
import SwiftUI

struct EditMemoryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let entry: MemoryEntry
    @State private var title: String
    @State private var summary: String
    @State private var category: MemoryCategory
    @State private var showSaveError = false
    @State private var saveError = ""

    init(entry: MemoryEntry) {
        self.entry = entry
        _title = State(initialValue: entry.title)
        _summary = State(initialValue: entry.summary)
        _category = State(initialValue: entry.category)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Title") {
                    TextField("Title", text: $title, axis: .vertical)
                        .lineLimit(1...4)
                }

                Section("Summary") {
                    TextField("Summary", text: $summary, axis: .vertical)
                        .lineLimit(4...12)
                }

                Section("Category") {
                    Picker("Category", selection: $category) {
                        Text("Self").tag(MemoryCategory.selfReflection)
                        Text("Insight").tag(MemoryCategory.insight)
                        Text("Connection").tag(MemoryCategory.connection)
                    }
                }
            }
            .navigationTitle("Edit memory")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!canSave)
                }
            }
            .alert("Couldn't save memory", isPresented: $showSaveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError)
            }
        }
    }

    private func save() {
        guard canSave else { return }
        let previousTitle = entry.title
        let previousSummary = entry.summary
        let previousCategory = entry.categoryRawValue

        entry.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.summary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.categoryRawValue = category.rawValue

        do {
            try modelContext.save()
            dismiss()
        } catch {
            entry.title = previousTitle
            entry.summary = previousSummary
            entry.categoryRawValue = previousCategory
            saveError = error.localizedDescription
            showSaveError = true
        }
    }
}

#if DEBUG
#Preview("Edit Memory") {
    EditMemoryView(
        entry: MemoryEntry(
            date: .now,
            title: "I can ask for support",
            summary: "A conversation with someone I trust could help me see the choice more clearly.",
            category: .connection
        )
    )
    .modelContainer(for: MemoryEntry.self, inMemory: true)
}
#endif
