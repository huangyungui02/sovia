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
        .navigationBarTitleDisplayMode(.inline)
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
                listRow(for: entry, at: date)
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
                Text("Add a small step, or find one through a conversation.")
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
                    let isSelected = filter == item
                    Button {
                        filter = item
                    } label: {
                        Text(item.title)
                            .font(.subheadline.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? .primary : .secondary)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .background {
                                Capsule()
                                    .fill(isSelected ? Color(.secondarySystemFill) : Color.clear)
                            }
                            .overlay {
                                Capsule()
                                    .strokeBorder(Color(.separator).opacity(isSelected ? 0 : 0.85), lineWidth: 1)
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }

    @ViewBuilder
    private func listRow(for entry: ActionListEntry, at date: Date) -> some View {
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
            ActionCard(item: row.item, status: row.status, relativeTo: date) {
                selectedAction = row.item
            }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    switch row.status {
                    case .abandoned:
                        Button("Restore", systemImage: "arrow.uturn.backward") {
                            withAnimation { row.item.restore() }
                        }
                        .tint(swipeActionTint)
                    case .completed:
                        Button("Reopen", systemImage: "arrow.uturn.backward") {
                            withAnimation { row.item.reopen() }
                        }
                        .tint(swipeActionTint)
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
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        withAnimation { modelContext.delete(row.item) }
                    }
                    .tint(.red)
                }
                .listRowInsets(.init(top: 8, leading: 18, bottom: 8, trailing: 10))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        }
    }
}

extension ActionStatus {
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
    @Environment(\.locale) private var locale

    @Bindable var item: ActionItem
    let status: ActionStatus
    let relativeTo: Date
    let onOpen: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            Button {
                withAnimation {
                    if status == .completed {
                        item.reopen()
                    } else {
                        item.markComplete()
                    }
                }
            } label: {
                Image(systemName: statusIcon)
                    .font(.title2)
                    .foregroundStyle(status == .active || status == .paused ? Color.secondary : Color.primary)
            }
            .buttonStyle(.plain)
            .disabled(status == .abandoned)
            .accessibilityLabel(status == .completed ? LocalizedStringKey("Reopen") : LocalizedStringKey("Complete"))
            Button(action: onOpen) {
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(item.title)
                            .font(.subheadline.weight(.medium))
                        HStack(spacing: 4) {
                            Image(systemName: "calendar")
                            Text(RelativeDayText.format(displayDate, relativeTo: relativeTo, locale: locale))
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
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

#if DEBUG
#Preview("App Store 4 · Turn clarity into action.") {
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
