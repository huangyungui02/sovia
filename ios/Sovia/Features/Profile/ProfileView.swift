import SwiftData
import SwiftUI

private enum ProfileSection: String, Identifiable {
    case biography
    case chapter
    case values
    case goals
    case patterns
    case strengths
    case challenges
    case belief

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .biography: "Who I Am"
        case .chapter: "Current Chapter"
        case .values: "Core Values"
        case .goals: "Goals"
        case .patterns: "Patterns"
        case .strengths: "Strengths"
        case .challenges: "Challenges"
        case .belief: "Beliefs & Philosophy"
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
            VStack(alignment: .leading, spacing: 32) {
                editableSection(.chapter) {
                    if let profile, !profile.chapter.isEmpty || !profile.chapterDetail.isEmpty {
                        VStack(alignment: .leading, spacing: 14) {
                            if !profile.chapter.isEmpty {
                                Text(profile.chapter)
                                    .font(.title2.weight(.medium))
                            }
                            if !profile.chapterDetail.isEmpty {
                                Text(profile.chapterDetail)
                                    .font(.subheadline)
                                    .lineSpacing(5)
                            }
                        }
                    } else {
                        placeholder
                    }
                }

                editableSection(.biography) {
                    if let profile, !profile.biography.isEmpty {
                        Text(profile.biography)
                            .font(.body)
                            .lineSpacing(6)
                    } else {
                        placeholder
                    }
                }

                editableSection(.values) {
                    if let profile, !profile.matters.isEmpty {
                        ProfileFlowLayout(spacing: 8) {
                            ForEach(Array(profile.matters.enumerated()), id: \.offset) { _, value in
                                Text(value)
                                    .font(.subheadline.weight(.medium))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .overlay {
                                        Capsule().strokeBorder(.primary.opacity(0.2), lineWidth: 1)
                                    }
                            }
                        }
                    } else {
                        placeholder
                    }
                }

                editableSection(.goals) {
                    if let profile, !profile.goals.isEmpty {
                        VStack(alignment: .leading, spacing: 18) {
                            ForEach(Array(profile.goals.enumerated()), id: \.offset) { _, goal in
                                observationRow {
                                    Text(goal)
                                        .font(.subheadline)
                                        .lineSpacing(4)
                                }
                            }
                        }
                    } else {
                        placeholder
                    }
                }

                editableSection(.patterns) {
                    observations(profile?.patterns ?? [])
                }
                editableSection(.strengths) {
                    observations(profile?.strengths ?? [])
                }
                editableSection(.challenges) {
                    observations(profile?.challenges ?? [])
                }
                editableSection(.belief) {
                    if let profile, !profile.belief.isEmpty {
                        Text(profile.belief)
                            .font(.body)
                            .lineSpacing(6)
                    } else {
                        placeholder
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(.primary)
        .navigationTitle("Me")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editingDestination) { destination in
            ProfileSectionEditorView(profile: destination.profile, section: destination.section)
        }
    }

    private var placeholder: some View {
        Text("Tap to add")
            .font(.subheadline)
    }

    private func editableSection<Content: View>(
        _ section: ProfileSection,
        @ViewBuilder content: () -> Content
    ) -> some View {
        Button {
            let editingProfile: ReflectionProfile
            if let profile {
                editingProfile = profile
            } else {
                editingProfile = ReflectionProfile()
            }
            editingDestination = ProfileEditingDestination(profile: editingProfile, section: section)
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(section.title).font(.title3.weight(.semibold))
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.weight(.medium))
                }
                content()
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .foregroundStyle(.primary)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("profile.section." + section.rawValue)
    }

    @ViewBuilder
    private func observations(_ values: [String]) -> some View {
        if values.isEmpty {
            placeholder
        } else {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(values.enumerated()), id: \.offset) { _, value in
                    observationRow {
                        Text(value)
                            .font(.subheadline)
                            .lineSpacing(4)
                    }
                }
            }
        }
    }

    private func observationRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("•")
                .font(.subheadline)
                .frame(width: 8)
                .accessibilityHidden(true)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct ProfileSectionEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let profile: ReflectionProfile
    let section: ProfileSection
    @State private var draft: String
    @State private var chapterDetailDraft: String

    init(profile: ReflectionProfile, section: ProfileSection) {
        self.profile = profile
        self.section = section
        _draft = State(initialValue: Self.initialDraft(for: section, profile: profile))
        _chapterDetailDraft = State(initialValue: profile.chapterDetail)
    }

    var body: some View {
        NavigationStack {
            Form {
                switch section {
                case .biography:
                    TextField("Description", text: $draft, axis: .vertical)
                        .lineLimit(3...8)
                case .chapter:
                    TextField("Chapter", text: $draft)
                    TextField("Description", text: $chapterDetailDraft, axis: .vertical)
                        .lineLimit(2...6)
                case .values:
                    TextField("Comma-separated values", text: $draft, axis: .vertical)
                        .lineLimit(2...8)
                case .goals:
                    TextField("One goal per line", text: $draft, axis: .vertical)
                        .lineLimit(3...8)
                case .belief:
                    TextField("A belief that guides you", text: $draft, axis: .vertical)
                        .lineLimit(2...6)
                case .patterns:
                    TextField("One pattern per line", text: $draft, axis: .vertical)
                        .lineLimit(2...8)
                case .strengths:
                    TextField("One strength per line", text: $draft, axis: .vertical)
                        .lineLimit(2...8)
                case .challenges:
                    TextField("One challenge per line", text: $draft, axis: .vertical)
                        .lineLimit(2...8)
                }
            }
            .navigationTitle(section.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                }
            }
        }
    }

    private static func initialDraft(for section: ProfileSection, profile: ReflectionProfile) -> String {
        switch section {
        case .biography: profile.biography
        case .chapter: profile.chapter
        case .values: profile.matters.joined(separator: ", ")
        case .goals: profile.goals.joined(separator: "\n")
        case .patterns: profile.patterns.joined(separator: "\n")
        case .strengths: profile.strengths.joined(separator: "\n")
        case .challenges: profile.challenges.joined(separator: "\n")
        case .belief: profile.belief
        }
    }

    private func save() {
        switch section {
        case .biography:
            profile.biography = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        case .chapter:
            profile.chapter = draft.trimmingCharacters(in: .whitespacesAndNewlines)
            profile.chapterDetail = chapterDetailDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        case .values:
            profile.matters = draft
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        case .goals:
            profile.goals = lines
        case .patterns:
            profile.patterns = lines
        case .strengths:
            profile.strengths = lines
        case .challenges:
            profile.challenges = lines
        case .belief:
            profile.belief = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if profile.modelContext == nil {
            modelContext.insert(profile)
        }
        dismiss()
    }

    private var lines: [String] {
        draft
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

private struct ProfileFlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal: proposal, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(
            proposal: ProposedViewSize(width: bounds.width, height: proposal.height),
            subviews: subviews
        )
        for (index, point) in result.points.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y),
                anchor: .topLeading,
                proposal: .unspecified
            )
        }
    }

    private func arrange(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, points: [CGPoint]) {
        let width = proposal.width ?? 300
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var points: [CGPoint] = []

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        return (CGSize(width: width, height: y + rowHeight), points)
    }
}

#if DEBUG
#Preview("Me overview") {
    NavigationStack { ProfileView() }
        .modelContainer(PreviewData.makeModelContainer())
}

#Preview("Me with partial profile") {
    NavigationStack { ProfileView() }
        .modelContainer(PreviewData.makeSparseProfileContainer())
}
#endif
