import SwiftData
import SwiftUI

struct ActionConfirmationView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query private var profiles: [ReflectionProfile]
    @State private var approveProfileUpdates = true
    @State private var saveError: String?
    @State private var didSaveChoices = false

    let summary: SessionSummary
    let memoryID: UUID?
    let onComplete: () throws -> Void
    @State private var selectedActions: Set<SuggestedAction>
    @ScaledMetric(relativeTo: .body) private var summaryFontSize = 19

    init(summary: SessionSummary, memoryID: UUID?, onComplete: @escaping () throws -> Void) {
        self.summary = summary
        self.memoryID = memoryID
        self.onComplete = onComplete
        _selectedActions = State(initialValue: Set(summary.actions))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                    VStack(alignment: .leading, spacing: 24) {
                        Text(summary.memory.title)
                            .font(.system(.title, design: .serif).weight(.medium))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(summary.memory.summary)
                            .font(.system(size: summaryFontSize, weight: .regular))
                            .lineSpacing(8)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if summary.profilePatch.hasChanges {
                        let patch = summary.profilePatch
                        Divider()
                        VStack(alignment: .leading, spacing: 24) {
                            Text("Update personal profile")
                                .font(.title3.weight(.semibold))
                                .accessibilityAddTraits(.isHeader)
                            VStack(alignment: .leading, spacing: 24) {
                                ForEach(Array(patch.suggestions.enumerated()), id: \.offset) { _, suggestion in
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(suggestion.title)
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                        Text(suggestion.details)
                                            .font(.body)
                                            .lineSpacing(4)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                            Toggle("Save to my profile", isOn: $approveProfileUpdates)
                                .font(.body)
                                .tint(Color.primary.opacity(0.65))
                                .padding(.top, 8)
                                .accessibilityIdentifier("session.approveProfileUpdates")
                        }
                    }

                    if !summary.actions.isEmpty {
                        Divider()
                        VStack(alignment: .leading, spacing: 20) {
                            Text("Choose actions to add")
                                .font(.title3.weight(.semibold))
                                .accessibilityAddTraits(.isHeader)
                            VStack(spacing: 0) {
                                ForEach(Array(summary.actions.enumerated()), id: \.element.id) { index, action in
                                    if index > 0 { Divider() }
                                    actionChoice(action)
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 28)
                .padding(.top, 28)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) { confirmationButton }
            .navigationTitle("Session complete")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        finishWithoutActions()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Not now")
                }
            }
        }
        .presentationDetents([.large])
    }

    private func actionChoice(_ action: SuggestedAction) -> some View {
        let isSelected = selectedActions.contains(action)
        return Button {
            if isSelected {
                selectedActions.remove(action)
            } else {
                selectedActions.insert(action)
            }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(action.title)
                        .font(.body)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("In \(action.dueInDays) days")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3.weight(.light))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary.opacity(0.5))
            }
            .foregroundStyle(.primary)
            .padding(.vertical, 18)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var confirmationButton: some View {
        Button {
            addSelectedActions()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.right")
                if selectedActions.isEmpty {
                    Text("Done")
                } else {
                    Text("Add \(selectedActions.count)")
                }
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .padding(.horizontal, 28)
        .padding(.top, 16)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity)
        .background(.background)
        .alert("Couldn't save your choices", isPresented: Binding(
            get: { saveError != nil }, set: { if !$0 { saveError = nil } }
        )) {
            Button("OK") { saveError = nil }
        } message: {
            Text(saveError ?? "")
        }
    }

    private func finishWithoutActions() {
        completeConfirmation()
    }

    private func addSelectedActions() {
        if !didSaveChoices {
            for action in selectedActions {
                let targetDay = Calendar.current.date(byAdding: .day, value: action.dueInDays, to: .now) ?? .now
                let dueDate = ActionItem.endOfDay(containing: targetDay)
                modelContext.insert(
                    ActionItem(
                        title: action.title,
                        dueDate: dueDate,
                        memoryID: memoryID
                    )
                )
            }
            if approveProfileUpdates, summary.profilePatch.hasChanges {
                let patch = summary.profilePatch
                let profile = profiles.first ?? ReflectionProfile()
                if profile.modelContext == nil { modelContext.insert(profile) }
                profile.apply(patch)
            }
            do {
                try modelContext.save()
                didSaveChoices = true
            } catch {
                modelContext.rollback()
                saveError = error.localizedDescription
                return
            }
        }

        completeConfirmation()
    }

    private func completeConfirmation() {
        do {
            try onComplete()
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}

#if DEBUG
#Preview("App Store 3 · Clear your mind. Find your next step.") {
    ActionConfirmationView(summary: PreviewData.makeSessionSummary(), memoryID: UUID(), onComplete: {})
        .modelContainer(PreviewData.makeModelContainer())
}
#endif
