import SwiftData
import SwiftUI

private enum ActionFilter: CaseIterable, Identifiable {
    case all
    case active
    case paused
    case abandoned
    case completed
    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .all: "All"
        case .active: "Active"
        case .paused: "Paused"
        case .abandoned: "Abandoned"
        case .completed: "Completed"
        }
    }
}

private enum ActionSheet: Identifiable {
    case add
    case abandon(ActionItem)

    var id: AnyHashable {
        switch self {
        case .add:
            "add"
        case .abandon(let item):
            ObjectIdentifier(item)
        }
    }
}

private struct ActionRow: Identifiable {
    struct ID: Hashable {
        let item: ObjectIdentifier
        let status: ActionStatus
    }

    let item: ActionItem
    let status: ActionStatus

    var id: ID {
        ID(item: ObjectIdentifier(item), status: status)
    }
}

private enum ActionListEntry: Identifiable {
    enum ID: Hashable {
        case header(ActionStatus)
        case row(ActionRow.ID)
    }

    case header(ActionStatus)
    case row(ActionRow)

    var id: ID {
        switch self {
        case .header(let status): .header(status)
        case .row(let row): .row(row.id)
        }
    }
}

struct ActionsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ActionItem.createdAt) private var items: [ActionItem]
    @State private var filter: ActionFilter = .all
    @State private var presentedSheet: ActionSheet?
    @State private var selectedAction: ActionItem?

    private func filteredItems(at date: Date) -> [ActionItem] {
        switch filter {
        case .all: items
        case .active: items.filter { $0.status(at: date) == .active }
        case .completed: items.filter { $0.status(at: date) == .completed }
        case .paused: items.filter { $0.status(at: date) == .paused }
        case .abandoned: items.filter { $0.status(at: date) == .abandoned }
        }
    }

    private var swipeActionTint: Color {
        colorScheme == .dark ? Color(.systemGray2) : Color.primary
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            actionsList(at: context.date)
        }
        .navigationTitle("Actions")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: { presentedSheet = .add }) {
                    Label("Add action", systemImage: "plus")
                }
            }
        }
        .sheet(item: $presentedSheet) { destination in
            switch destination {
            case .add:
                AddActionView()
            case .abandon(let item):
                AbandonActionView(item: item)
            }
        }
        .navigationDestination(item: $selectedAction) { item in
            ActionDetailView(item: item)
        }
    }

    private func actionsList(at date: Date) -> some View {
        let visibleItems = filteredItems(at: date)
        let entries = listEntries(from: visibleItems, at: date)

        return List {
            if !items.isEmpty {
                filters
                    .listRowInsets(.init(top: 0, leading: 18, bottom: 12, trailing: 18))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            if visibleItems.isEmpty {
                emptyState
                    .listRowInsets(.init(top: 10, leading: 24, bottom: 0, trailing: 24))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            ForEach(entries) { entry in
                listRow(for: entry)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(items.isEmpty ? LocalizedStringKey("No actions yet") : LocalizedStringKey("No actions in this category"))
                .font(.system(.title3, design: .serif).weight(.medium))
            if items.isEmpty {
                Text("Add a small step, or find one through reflection.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 48)
    }

    private func listEntries(from source: [ActionItem], at date: Date) -> [ActionListEntry] {
        ActionStatus.allCases.flatMap { status -> [ActionListEntry] in
            let rows = sortedRows(for: status, from: source, at: date)
            guard !rows.isEmpty else { return [] }
            return [.header(status)] + rows.map { .row($0) }
        }
    }

    private func sortedRows(
        for status: ActionStatus,
        from source: [ActionItem],
        at date: Date
    ) -> [ActionRow] {
        source
            .filter { $0.status(at: date) == status }
            .sorted { lhs, rhs in
                switch status {
                case .active:
                    lhs.dueDate < rhs.dueDate
                case .completed:
                    lhs.completionDate > rhs.completionDate
                case .paused:
                    lhs.dueDate > rhs.dueDate
                case .abandoned:
                    lhs.abandonmentDate > rhs.abandonmentDate
                }
            }
            .map { ActionRow(item: $0, status: status) }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ActionFilter.allCases) { item in
                    Button { withAnimation { filter = item } } label: {
                        Text(item.title)
                            .font(.caption)
                            .foregroundStyle(filter == item ? Color(.systemBackground) : Color.primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(filter == item ? Color.primary : Color(.secondarySystemFill), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private func listRow(for entry: ActionListEntry) -> some View {
        switch entry {
        case .header(let status):
            Text(status.sectionTitle)
                .font(.headline)
                .foregroundStyle(.primary)
                .padding(.top, 18)
                .listRowInsets(.init(top: 0, leading: 18, bottom: 4, trailing: 18))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        case .row(let row):
            ActionCard(item: row.item, status: row.status) {
                selectedAction = row.item
            }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    switch row.status {
                    case .abandoned:
                        Button("Restore", systemImage: "arrow.uturn.backward") {
                            withAnimation { row.item.restore() }
                        }
                        .tint(swipeActionTint)
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            guard row.item.isCancelled else { return }
                            withAnimation { modelContext.delete(row.item) }
                        }
                        .tint(.red)
                    case .completed:
                        Button("Reopen", systemImage: "arrow.uturn.backward") {
                            withAnimation { row.item.reopen() }
                        }
                        .tint(swipeActionTint)
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            guard row.item.isComplete else { return }
                            withAnimation { modelContext.delete(row.item) }
                        }
                        .tint(.red)
                    case .active, .paused:
                        Button("Complete", systemImage: "checkmark") {
                            withAnimation { row.item.markComplete() }
                        }
                        .tint(swipeActionTint)
                        Button("Abandon", systemImage: "xmark") {
                            presentedSheet = .abandon(row.item)
                        }
                        .tint(.red)
                    }
                }
                .listRowInsets(.init(top: 8, leading: 18, bottom: 8, trailing: 10))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        }
    }
}

private extension ActionStatus {
    var sectionTitle: LocalizedStringKey {
        switch self {
        case .active: "Active"
        case .completed: "Completed"
        case .paused: "Paused"
        case .abandoned: "Abandoned"
        }
    }
}

private struct ActionCard: View {
    @Bindable var item: ActionItem
    let status: ActionStatus
    let onOpen: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            Button {
                withAnimation {
                    item.markComplete()
                }
            } label: {
                Image(systemName: statusIcon)
                    .font(.title2)
                    .foregroundStyle(status == .active || status == .paused ? Color.secondary : Color.primary)
            }
            .buttonStyle(.plain)
            .disabled(status == .completed || status == .abandoned)
            Button(action: onOpen) {
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(item.title)
                            .font(.subheadline.weight(.medium))
                            .strikethrough(status == .abandoned, color: .secondary)
                        HStack(spacing: 4) {
                            Image(systemName: "calendar")
                            Text(displayDate, format: .relative(presentation: .numeric, unitsStyle: .wide))
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        if status == .abandoned {
                            Text(item.cancellationReason)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 15)
        .padding(.vertical, 15)
        .padding(.trailing, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var statusIcon: String {
        switch status {
        case .active: "circle"
        case .completed: "checkmark.circle.fill"
        case .paused: "pause.circle.fill"
        case .abandoned: "xmark.circle.fill"
        }
    }

    private var displayDate: Date {
        switch status {
        case .active, .paused:
            item.dueDate
        case .completed:
            item.completionDate
        case .abandoned:
            item.abandonmentDate
        }
    }
}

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

private struct AddActionView: View {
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

private struct AbandonActionView: View {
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

#if DEBUG
#Preview("Actions") {
    NavigationStack {
        ActionsView()
    }
    .modelContainer(PreviewData.makeModelContainer())
}

#Preview("Actions Dark") {
    NavigationStack {
        ActionsView()
    }
    .preferredColorScheme(.dark)
    .modelContainer(PreviewData.makeModelContainer())
}

#Preview("Actions Empty") {
    NavigationStack {
        ActionsView()
    }
    .modelContainer(for: [ActionItem.self, MemoryEntry.self], inMemory: true)
}
#endif
