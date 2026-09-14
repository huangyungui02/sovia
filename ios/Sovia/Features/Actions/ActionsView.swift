import SwiftData
import SwiftUI

private enum ActionFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case inProgress = "In Progress"
    case toReview = "To Review"
    case completed = "Completed"
    var id: Self { self }
}

struct ActionsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ActionItem.createdAt) private var items: [ActionItem]
    @State private var filter: ActionFilter = .all
    @State private var showComposer = false

    private var filteredItems: [ActionItem] {
        switch filter {
        case .all: items
        case .inProgress, .toReview: items.filter { !$0.isComplete }
        case .completed: items.filter(\.isComplete)
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                filters
                actionSection(title: "In Progress", items: filteredItems.filter { !$0.isComplete })
                actionSection(title: "Completed", items: filteredItems.filter(\.isComplete))
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 24)
        }
        .navigationTitle("Actions")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: { showComposer = true }) {
                    Label("Add action", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showComposer) { AddActionView() }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ActionFilter.allCases) { item in
                    Button { withAnimation { filter = item } } label: {
                        Text(item.rawValue)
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
    private func actionSection(title: String, items: [ActionItem]) -> some View {
        if !items.isEmpty {
            Text(title).font(.headline).padding(.top, 6)
            ForEach(items) { item in
                ActionCard(item: item) {
                    withAnimation { modelContext.delete(item) }
                }
            }
        }
    }
}

private struct ActionCard: View {
    @Bindable var item: ActionItem
    let delete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            Button {
                withAnimation { item.isComplete.toggle() }
            } label: {
                Image(systemName: item.isComplete ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(item.isComplete ? Color.black : Color.secondary)
            }
            VStack(alignment: .leading, spacing: 9) {
                Text(item.title)
                    .font(.subheadline.weight(.medium))
                    .strikethrough(item.isComplete, color: .secondary)
                HStack(spacing: 6) {
                    tag(item.category)
                    if !item.secondaryTag.isEmpty { tag(item.secondaryTag) }
                }
                Label(item.isComplete ? "Completed \(item.dueDate.formatted(date: .abbreviated, time: .omitted))" : "Due \(item.dueDate.formatted(date: .abbreviated, time: .omitted))", systemImage: "calendar")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Menu {
                Button(item.isComplete ? "Mark in progress" : "Mark complete") { item.isComplete.toggle() }
                Button("Delete", role: .destructive, action: delete)
            } label: {
                Image(systemName: "ellipsis").foregroundStyle(.primary).padding(.vertical, 4)
            }
        }
        .padding(15)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func tag(_ title: String) -> some View {
        Text(title)
            .font(.caption)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color(.tertiarySystemFill), in: Capsule())
    }
}

private struct AddActionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var title = ""
    @State private var category = "Personal"
    @State private var dueDate = Date.now

    var body: some View {
        NavigationStack {
            Form {
                TextField("What will you do?", text: $title, axis: .vertical)
                TextField("Category", text: $category)
                DatePicker("Due date", selection: $dueDate, displayedComponents: .date)
            }
            .navigationTitle("New action")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        modelContext.insert(ActionItem(title: title, category: category, secondaryTag: "", dueDate: dueDate))
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
