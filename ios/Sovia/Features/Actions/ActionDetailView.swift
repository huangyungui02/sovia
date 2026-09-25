import SwiftData
import SwiftUI

struct ActionDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable var item: ActionItem
    @Query private var memories: [MemoryEntry]
    @State private var title: String
    @State private var dueDate: Date
    @State private var showAbandonSheet = false
    @State private var showDeleteConfirmation = false
    @State private var showDeleteError = false
    @State private var showSaveError = false
    @State private var saveError = ""
    @State private var deleteError = ""

    init(item: ActionItem) {
        self.item = item
        let sourceMemoryID = item.memoryID ?? UUID()
        _memories = Query(filter: #Predicate<MemoryEntry> { $0.id == sourceMemoryID })
        _title = State(initialValue: item.title)
        _dueDate = State(initialValue: item.dueDate)
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var status: ActionStatus {
        item.status()
    }

    private var sourceMemory: MemoryEntry? {
        guard let memoryID = item.memoryID else { return nil }
        return memories.first { $0.id == memoryID }
    }

    var body: some View {
        Form {
            Section("Action") {
                TextField("Title", text: $title, axis: .vertical)
                    .lineLimit(1...4)
            }

            Section("Schedule") {
                DatePicker("Due date", selection: $dueDate, displayedComponents: .date)
                LabeledContent("Created") {
                    Text(item.createdAt, format: .dateTime.year().month().day().hour().minute())
                }
            }

            Section("Status") {
                LabeledContent("Current status") {
                    Text(status.sectionTitle)
                }

                if let completedAt = item.completedAt {
                    LabeledContent("Completed at") {
                        Text(completedAt, format: .dateTime.year().month().day().hour().minute())
                    }
                }

                if let abandonedAt = item.abandonedAt {
                    LabeledContent("Abandoned at") {
                        Text(abandonedAt, format: .dateTime.year().month().day().hour().minute())
                    }
                }

                if status == .abandoned, !item.cancellationReason.isEmpty {
                    LabeledContent("Reason") {
                        Text(item.cancellationReason)
                            .multilineTextAlignment(.trailing)
                    }
                }
            }

            if let sourceMemory {
                Section("Origin") {
                    NavigationLink {
                        MemoryDetailView(entry: sourceMemory)
                    } label: {
                        LabeledContent("Memory") {
                            Text(sourceMemory.title)
                                .multilineTextAlignment(.trailing)
                                .lineLimit(2)
                        }
                    }
                }
            }

            Section {
                statusActions
            }
        }
        .navigationTitle("Action details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .disabled(trimmedTitle.isEmpty)
            }
        }
        .sheet(isPresented: $showAbandonSheet) {
            AbandonActionView(item: item)
        }
        .confirmationDialog(
            "Delete this action?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { deleteAction() }
        }
        .alert("Couldn't save action", isPresented: $showSaveError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError)
        }
        .alert("Couldn't delete action", isPresented: $showDeleteError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deleteError)
        }
    }

    @ViewBuilder
    private var statusActions: some View {
        switch status {
        case .active, .paused:
            Button("Complete", systemImage: "checkmark.circle") {
                withAnimation { item.markComplete() }
            }
            Button("Abandon", systemImage: "xmark.circle", role: .destructive) {
                showAbandonSheet = true
            }
        case .completed:
            Button("Reopen", systemImage: "arrow.uturn.backward") {
                withAnimation { item.reopen() }
            }
            Button("Delete", systemImage: "trash", role: .destructive) {
                showDeleteConfirmation = true
            }
        case .abandoned:
            Button("Restore", systemImage: "arrow.uturn.backward") {
                withAnimation { item.restore() }
            }
        }
    }

    private func save() {
        guard !trimmedTitle.isEmpty else { return }
        let previousTitle = item.title
        let previousDueDate = item.dueDate
        item.title = trimmedTitle
        item.dueDate = ActionItem.endOfDay(containing: dueDate)

        do {
            try modelContext.save()
            dismiss()
        } catch {
            item.title = previousTitle
            item.dueDate = previousDueDate
            saveError = error.localizedDescription
            showSaveError = true
        }
    }

    private func deleteAction() {
        modelContext.delete(item)
        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            deleteError = error.localizedDescription
            showDeleteError = true
        }
    }
}

struct AddActionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var title = ""
    @State private var dueDate = Date.now

    var body: some View {
        NavigationStack {
            Form {
                TextField("What will you do?", text: $title, axis: .vertical)
                DatePicker("Due date", selection: $dueDate, displayedComponents: .date)
            }
            .navigationTitle("New action")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        modelContext.insert(ActionItem(title: title, dueDate: dueDate))
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct AbandonActionView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var item: ActionItem
    @State private var reason = ""
    @FocusState private var isReasonFocused: Bool

    private var trimmedReason: String {
        reason.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(
                        "Why are you abandoning this action?",
                        text: $reason,
                        axis: .vertical
                    )
                    .lineLimit(3...6)
                    .focused($isReasonFocused)
                } footer: {
                    Text("The reason will stay with this action until you delete it.")
                }
            }
            .navigationTitle("Abandon action")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Back") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Abandon Action", role: .destructive) {
                        item.abandon(reason: trimmedReason)
                        dismiss()
                    }
                    .disabled(trimmedReason.isEmpty)
                }
            }
        }
        .presentationDetents([.large])
        .task { isReasonFocused = true }
    }
}

