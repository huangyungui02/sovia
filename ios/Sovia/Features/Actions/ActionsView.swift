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

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                filters
                actionSection(title: "In Progress", items: filteredItems.filter(\.isInProgress))
                actionSection(title: "Completed", items: filteredItems.filter(\.isComplete))
                actionSection(title: "Cancelled", items: filteredItems.filter(\.isCancelled))
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 24)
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
                            .foregroundStyle(filter == item ? Color.white : .primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(filter == item ? Color.black : Color(.secondarySystemFill), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private func actionSection(title: LocalizedStringKey, items: [ActionItem]) -> some View {
        if !items.isEmpty {
            Text(title).font(.headline).padding(.top, 6)
            ForEach(items) { item in
                ActionCard(
                    item: item,
                    cancel: { presentedSheet = .cancel(item) },
                    delete: {
                        guard item.isCancelled else { return }
                        withAnimation { modelContext.delete(item) }
                    }
                )
            }
        }
    }
}

private struct ActionCard: View {
    @Bindable var item: ActionItem
    let cancel: () -> Void
    let delete: () -> Void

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
                    .foregroundStyle(item.isComplete || item.isCancelled ? Color.black : Color.secondary)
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
            Menu {
                if item.isCancelled {
                    Button("Delete", role: .destructive, action: delete)
                } else if item.isComplete {
                    Button("Mark in progress") { item.markInProgress() }
                } else {
                    Button("Mark complete") { item.markComplete() }
                    Button("Cancel action", role: .destructive, action: cancel)
                }
            } label: {
                Image(systemName: "ellipsis").foregroundStyle(.primary).padding(.vertical, 4)
            }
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
#endif
