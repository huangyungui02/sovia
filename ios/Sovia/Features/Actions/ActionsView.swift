import SwiftData
import SwiftUI

private enum ActionFilter: CaseIterable, Identifiable {
    case all
    case inProgress
    case completed
    case cancelled
    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .all: "All"
        case .inProgress: "In Progress"
        case .completed: "Completed"
        case .cancelled: "Cancelled"
        }
    }
}

private enum ActionSheet: Identifiable {
    case add
    case cancel(ActionItem)

    var id: AnyHashable {
        switch self {
        case .add:
            "add"
        case .cancel(let item):
            ObjectIdentifier(item)
        }
    }
}

struct ActionsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ActionItem.createdAt) private var items: [ActionItem]
    @State private var filter: ActionFilter = .all
    @State private var presentedSheet: ActionSheet?

    private var filteredItems: [ActionItem] {
        switch filter {
        case .all: items
        case .inProgress: items.filter(\.isInProgress)
        case .completed: items.filter(\.isComplete)
        case .cancelled: items.filter(\.isCancelled)
        }
    }

    private var swipeActionTint: Color {
        colorScheme == .dark ? Color(.systemGray2) : Color.primary
    }

    var body: some View {
        List {
            filters
                .listRowInsets(.init(top: 0, leading: 18, bottom: 12, trailing: 18))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            actionSection(title: "In Progress", items: filteredItems.filter(\.isInProgress))
            actionSection(title: "Completed", items: filteredItems.filter(\.isComplete))
            actionSection(title: "Cancelled", items: filteredItems.filter(\.isCancelled))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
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
            case .cancel(let item):
                CancelActionView(item: item)
            }
        }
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
    private func actionSection(title: LocalizedStringKey, items: [ActionItem]) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { item in
                    ActionCard(item: item)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if item.isCancelled {
                                Button("Restore", systemImage: "arrow.uturn.backward") {
                                    withAnimation { item.restore() }
                                }
                                .tint(swipeActionTint)
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    guard item.isCancelled else { return }
                                    withAnimation { modelContext.delete(item) }
                                }
                                .tint(.red)
                            } else if item.isComplete {
                                Button("Mark in progress", systemImage: "arrow.uturn.backward") {
                                    withAnimation { item.markInProgress() }
                                }
                                .tint(swipeActionTint)
                            } else {
                                Button("Mark complete", systemImage: "checkmark") {
                                    withAnimation { item.markComplete() }
                                }
                                .tint(swipeActionTint)
                                Button("Cancel action", systemImage: "xmark", role: .destructive) {
                                    presentedSheet = .cancel(item)
                                }
                                .tint(.red)
                            }
                        }
                        .listRowInsets(.init(top: 8, leading: 18, bottom: 8, trailing: 18))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
            } header: {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .textCase(nil)
            }
        }
    }
}

private struct ActionCard: View {
    @Bindable var item: ActionItem

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            Button {
                withAnimation {
                    if item.isComplete {
                        item.markInProgress()
                    } else {
                        item.markComplete()
                    }
                }
            } label: {
                Image(systemName: statusIcon)
                    .font(.title2)
                    .foregroundStyle(item.isComplete || item.isCancelled ? Color.primary : Color.secondary)
            }
            .disabled(item.isCancelled)
            VStack(alignment: .leading, spacing: 8) {
                Text(item.title)
                    .font(.subheadline.weight(.medium))
                    .strikethrough(item.isComplete || item.isCancelled, color: .secondary)
                statusLabel
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if item.isCancelled {
                    Text(item.cancellationReason)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 4)
        }
        .padding(15)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private var statusIcon: String {
        if item.isCancelled { return "xmark.circle.fill" }
        return item.isComplete ? "checkmark.circle.fill" : "circle"
    }

    private var statusLabel: some View {
        Label {
            if item.isCancelled {
                Text("Cancelled")
            } else if item.isComplete {
                Text("Completed \(item.dueDate.formatted(date: .abbreviated, time: .omitted))")
            } else {
                Text("Due \(item.dueDate.formatted(date: .abbreviated, time: .omitted))")
            }
        } icon: {
            Image(systemName: item.isCancelled ? "xmark.circle" : "calendar")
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

private struct CancelActionView: View {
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
                        "Why are you cancelling this action?",
                        text: $reason,
                        axis: .vertical
                    )
                    .lineLimit(3...6)
                    .focused($isReasonFocused)
                } footer: {
                    Text("The reason will stay with this action until you delete it.")
                }
            }
            .navigationTitle("Cancel action")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Back") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Cancel Action", role: .destructive) {
                        item.cancel(reason: trimmedReason)
                        dismiss()
                    }
                    .disabled(trimmedReason.isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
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
#endif
