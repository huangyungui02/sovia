import SwiftData
import SwiftUI

struct MentorChoiceView: View {
    let dimension: MentorDimension
    @Binding var configuration: MentorConfiguration
    var showsStepTitle = true
    var prioritizesSelectedOptions = false

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if showsStepTitle {
                Text(dimension.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text(dimension.question)
                .font(.system(.title, design: .serif).weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 10) {
                ForEach(orderedOptions) { option in
                    optionButton(option)
                }
            }
            .animation(.snappy, value: dimension.selections(in: configuration))
        }
    }

    private var orderedOptions: [MentorOption] {
        guard prioritizesSelectedOptions else { return dimension.options }
        return dimension.optionsPrioritizingSelection(in: configuration)
    }

    private func optionButton(_ option: MentorOption) -> some View {
        let selected = dimension.selections(in: configuration)
        let isSelected = selected.contains(option.id)
        return Button {
            var updated = selected
            if isSelected {
                updated.removeAll { $0 == option.id }
            } else {
                updated.append(option.id)
            }
            dimension.setSelections(updated, in: &configuration)
        } label: {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(option.title).font(.body.weight(.semibold))
                    Text(option.detail).font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .padding(.top, 2)
            }
            .padding(16)
            .foregroundStyle(.primary)
            .background(.primary.opacity(isSelected ? 0.09 : 0.03), in: RoundedRectangle(cornerRadius: 16))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("mentor.\(dimension.rawValue).\(option.id)")
    }
}

struct MentorSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var preferences: [MentorPreferences]
    @State private var draft = MentorConfiguration.defaultConfiguration
    @State private var loaded = false
    @State private var saveError: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                    ForEach(MentorDimension.allCases) { dimension in
                        MentorChoiceView(
                            dimension: dimension,
                            configuration: $draft,
                            showsStepTitle: false,
                            prioritizesSelectedOptions: true
                        )
                        if dimension != MentorDimension.allCases.last { Divider() }
                    }
                    if let saveError {
                        Text(saveError).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(28)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("Sovia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                }
            }
            .task {
                guard !loaded else { return }
                draft = preferences.first?.configuration ?? .defaultConfiguration
                loaded = true
            }
        }
    }

    private func save() {
        let preference = preferences.first ?? MentorPreferences()
        preference.apply(draft)
        if preference.modelContext == nil { modelContext.insert(preference) }
        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            saveError = String(localized: "Your mentor settings couldn't be saved. Please try again.")
        }
    }
}

#if DEBUG
#Preview {
    MentorSettingsView()
        .modelContainer(for: MentorPreferences.self, inMemory: true)
}
#endif
