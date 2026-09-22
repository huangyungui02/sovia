import Observation
import SwiftData
import SwiftUI

private enum ProfileSection: String, CaseIterable, Identifiable {
    case aboutMe, lifeContext, values, currentFocus, goals, desiredChanges
    case tensions, patterns, strengths, challenges

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .aboutMe: "About Me"
        case .lifeContext: "Life Context"
        case .currentFocus: "Current Focus"
        case .values: "What Matters to Me"
        case .goals: "Long-Term Goals"
        case .desiredChanges: "Desired Changes"
        case .tensions: "Inner Tensions"
        case .patterns: "Behavioral Patterns"
        case .strengths: "Abilities & Strengths"
        case .challenges: "Constraints & Challenges"
        }
    }

    var hint: LocalizedStringKey {
        switch self {
        case .aboutMe: "Background, roles, and experiences you want Sovia to know."
        case .lifeContext: "Your current stage of life, living situation, and important responsibilities."
        case .currentFocus: "The issues or themes you are facing, exploring, or moving forward over the coming weeks or months."
        case .values: "What is important to you?"
        case .goals: "Things you have decided to pursue over the long term."
        case .desiredChanges: "Changes you would like in your life, state of mind, or behavior."
        case .tensions: "Important wishes or values that pull you in different directions."
        case .patterns: "Recurring behaviors you recognize in yourself, without fixed labels."
        case .strengths: "Abilities, experience, and strengths you can build on."
        case .challenges: "Lasting constraints and difficulties that affect your choices or progress."
        }
    }

    func items(in profile: ReflectionProfile) -> [String] {
        switch self {
        case .currentFocus: profile.currentFocus
        case .values: profile.values
        case .goals: profile.goals
        case .desiredChanges: profile.desiredChanges
        case .tensions: profile.tensions
        case .patterns: profile.patterns
        case .strengths: profile.strengths
        case .challenges: profile.challenges
        default: []
        }
    }
}

private struct ProfileEditingDestination: Identifiable {
    let profile: ReflectionProfile
    let section: ProfileSection
    var id: ProfileSection { section }
}

struct ProfileView: View {
    @Query private var profiles: [ReflectionProfile]
    @State private var editingDestination: ProfileEditingDestination?

    private var profile: ReflectionProfile? { profiles.first }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                ForEach(ProfileSection.allCases) { section in
                    if section != ProfileSection.allCases.first {
                        Divider()
                    }
                    Button {
                        editingDestination = ProfileEditingDestination(
                            profile: profile ?? ReflectionProfile(), section: section
                        )
                    } label: {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text(section.title)
                                    .font(.system(.title3, design: .serif).weight(.semibold))
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption.weight(.medium))
                            }
                            if let profile {
                                sectionContent(section, profile: profile)
                            } else {
                                placeholder(section)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .foregroundStyle(.primary)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("profile.section." + section.rawValue)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .navigationTitle("Me")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SettingsView()
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("Settings")
                .accessibilityIdentifier("profile.settings")
            }
        }
        .sheet(item: $editingDestination) { destination in
            ProfileSectionEditorView(profile: destination.profile, section: destination.section)
        }
    }

    private func placeholder(_ section: ProfileSection) -> some View {
        Text(section.hint).font(.subheadline).foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func sectionContent(_ section: ProfileSection, profile: ReflectionProfile) -> some View {
        switch section {
        case .aboutMe:
            if profile.aboutMe.isEmpty { placeholder(section) } else { Text(profile.aboutMe).lineSpacing(5) }
        case .lifeContext:
            if profile.lifeContext.isEmpty { placeholder(section) } else { Text(profile.lifeContext).lineSpacing(5) }
        default:
            let items = section.items(in: profile)
            if items.isEmpty { placeholder(section) } else { observations(items) }
        }
    }

    private func observations(_ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, text in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(verbatim: "•").accessibilityHidden(true)
                    Text(text).lineSpacing(4).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }
}

@Observable
private final class ProfileItemDraft: Identifiable {
    let id = UUID()
    var text: String
    init(text: String) { self.text = text }
}

private struct ProfileSectionEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let profile: ReflectionProfile
    let section: ProfileSection
    @State private var draft: String
    @State private var items: [ProfileItemDraft]
    @State private var saveError: String?
    @FocusState private var focusedItem: UUID?

    init(profile: ReflectionProfile, section: ProfileSection) {
        self.profile = profile
        self.section = section
        let text: String
        switch section {
        case .aboutMe: text = profile.aboutMe
        case .lifeContext: text = profile.lifeContext
        default: text = ""
        }
        _draft = State(initialValue: text)
        _items = State(initialValue: section.items(in: profile).map { ProfileItemDraft(text: $0) })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section { Text(section.hint).foregroundStyle(.secondary) }
                switch section {
                case .aboutMe, .lifeContext:
                    Section {
                        TextField("Description", text: $draft, axis: .vertical).lineLimit(3...8)
                    }
                default:
                    itemEditor(section.title, items: $items, addID: "profile.addItem")
                }
                if let saveError { Text(saveError).foregroundStyle(.secondary) }
            }
            .navigationTitle(section.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
            }
        }
    }

    private func itemEditor(_ title: LocalizedStringKey, items: Binding<[ProfileItemDraft]>, addID: String) -> some View {
        Section(title) {
            ForEach(items.wrappedValue) { item in
                @Bindable var item = item
                HStack(alignment: .top, spacing: 12) {
                    TextField("Item", text: $item.text, axis: .vertical)
                        .lineLimit(1...6)
                        .focused($focusedItem, equals: item.id)
                        .padding(.vertical, 10)
                        .accessibilityIdentifier("profile.item." + item.id.uuidString)
                    Button {
                        if focusedItem == item.id { focusedItem = nil }
                        items.wrappedValue.removeAll { $0.id == item.id }
                    } label: {
                        Image(systemName: "minus.circle").frame(width: 44, height: 44)
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.primary)
                    .accessibilityLabel("Delete item")
                    .accessibilityIdentifier("profile.delete." + item.id.uuidString)
                }
            }
            Button {
                let item = ProfileItemDraft(text: "")
                items.wrappedValue.append(item)
                focusedItem = item.id
            } label: {
                Label("Add item", systemImage: "plus").frame(minHeight: 44)
            }
            .foregroundStyle(.primary)
            .accessibilityIdentifier(addID)
        }
    }

    private func save() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let values = items.map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        switch section {
        case .aboutMe: profile.aboutMe = text
        case .lifeContext: profile.lifeContext = text
        case .currentFocus: profile.currentFocus = values
        case .values: profile.values = values
        case .goals: profile.goals = values
        case .desiredChanges: profile.desiredChanges = values
        case .tensions: profile.tensions = values
        case .patterns: profile.patterns = values
        case .strengths: profile.strengths = values
        case .challenges: profile.challenges = values
        }
        if profile.modelContext == nil { modelContext.insert(profile) }
        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            saveError = String(localized: "Your profile couldn't be saved. Please try again.")
        }
    }
}

#if DEBUG
#Preview("App Store 5 · It knows you—and helps you know yourself") {
    NavigationStack { ProfileView() }.modelContainer(PreviewData.makeModelContainer())
}
#Preview("Me with partial profile") {
    NavigationStack { ProfileView() }.modelContainer(PreviewData.makeSparseProfileContainer())
}
#endif
