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

    var body: some View {
        Group {
            if let profile = profiles.first {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if !profile.chapter.isEmpty || !profile.chapterDetail.isEmpty {
                            chapterCard(profile: profile)
                        }

                        if !profile.biography.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            NavigationLink {
                                ProfileDetailView(profile: profile, editingDestination: $editingDestination)
                            } label: {
                                ProfileOverviewSection(title: "Who I Am", showsChevron: true) {
                                    Text(profile.biography)
                                        .foregroundStyle(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            .buttonStyle(.plain)
                        }

                        if !profile.matters.isEmpty {
                            NavigationLink {
                                ProfileDetailView(profile: profile, editingDestination: $editingDestination)
                            } label: {
                                ProfileOverviewSection(title: "Core Values", showsChevron: true) {
                                    ProfileFlowLayout(spacing: 8) {
                                        ForEach(profile.matters, id: \.self) { value in
                                            ProfileTag(value: value)
                                        }
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }

                        if !profile.goals.isEmpty {
                            NavigationLink {
                                ProfileDetailView(profile: profile, editingDestination: $editingDestination)
                            } label: {
                                ProfileOverviewSection(title: "Goals", showsChevron: true) {
                                    ProfileGoals(profile: profile)
                                }
                            }
                            .buttonStyle(.plain)
                        }

                        if !profile.patterns.isEmpty {
                            NavigationLink {
                                ProfileDetailView(profile: profile, editingDestination: $editingDestination)
                            } label: {
                                ProfileOverviewSection(title: "Patterns", showsChevron: true) {
                                    ProfileObservationRows(values: Array(profile.patterns.prefix(2)))
                                }
                            }
                            .buttonStyle(.plain)
                        }

                        if !profile.strengths.isEmpty {
                            NavigationLink {
                                ProfileDetailView(profile: profile, editingDestination: $editingDestination)
                            } label: {
                                ProfileOverviewSection(title: "Strengths", showsChevron: true) {
                                    ProfileObservationRows(values: Array(profile.strengths.prefix(2)))
                                }
                            }
                            .buttonStyle(.plain)
                        }

                        if !profile.challenges.isEmpty {
                            NavigationLink {
                                ProfileDetailView(profile: profile, editingDestination: $editingDestination)
                            } label: {
                                ProfileOverviewSection(title: "Challenges", showsChevron: true) {
                                    ProfileObservationRows(values: Array(profile.challenges.prefix(2)))
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            } else {
                ContentUnavailableView(
                    "Your profile is taking shape",
                    systemImage: "person.crop.circle",
                    description: Text("Complete a reflection to begin building a clearer picture of yourself.")
                )
            }
        }
        .navigationTitle("Me")
        .sheet(item: $editingDestination) { destination in
            ProfileSectionEditorView(profile: destination.profile, section: destination.section)
        }
    }

    private func chapterCard(profile: ReflectionProfile) -> some View {
        NavigationLink {
            ProfileDetailView(profile: profile, editingDestination: $editingDestination)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Current Chapter")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    if !profile.chapter.isEmpty {
                        Text(profile.chapter)
                            .font(.title3.weight(.semibold))
                    }
                    if !profile.chapterDetail.isEmpty {
                        Text(profile.chapterDetail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 3)
            }
            .foregroundStyle(.primary)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .stroke(Color.primary.opacity(0.12), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .padding(.bottom, 4)
    }
}

private struct ProfileDetailView: View {
    let profile: ReflectionProfile
    @Binding var editingDestination: ProfileEditingDestination?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ProfileDetailSection(title: "Who I Am", edit: { edit(.biography) }) {
                    Text(profile.biography)
                        .foregroundStyle(.secondary)
                }

                ProfileDetailSection(title: "Current Chapter", edit: { edit(.chapter) }) {
                    VStack(alignment: .leading, spacing: 8) {
                        if !profile.chapter.isEmpty {
                            Text(profile.chapter)
                                .font(.title3.weight(.semibold))
                        }
                        if !profile.chapterDetail.isEmpty {
                            Text(profile.chapterDetail)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if profile.chapter.isEmpty && profile.chapterDetail.isEmpty {
                            Text("Nothing added yet.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                }

                ProfileDetailSection(title: "Core Values", edit: { edit(.values) }) {
                    ProfileFlowLayout(spacing: 8) {
                        ForEach(profile.matters, id: \.self) { value in
                            ProfileTag(value: value)
                        }
                    }
                }

                ProfileDetailSection(title: "Goals", edit: { edit(.goals) }) {
                    ProfileGoals(profile: profile)
                }

                ProfileDetailSection(title: "Patterns", edit: { edit(.patterns) }) {
                    ProfileObservationRows(values: profile.patterns)
                }

                ProfileDetailSection(title: "Strengths", edit: { edit(.strengths) }) {
                    ProfileObservationRows(values: profile.strengths)
                }

                ProfileDetailSection(title: "Challenges", edit: { edit(.challenges) }) {
                    ProfileObservationRows(values: profile.challenges)
                }

                ProfileDetailSection(title: "Beliefs & Philosophy", edit: { edit(.belief) }) {
                    if !profile.belief.isEmpty {
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: "quote.opening")
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(profile.belief)
                                .font(.body.italic())
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .multilineTextAlignment(.center)
                        }
                        .padding(16)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
                    } else {
                        Text("Nothing added yet.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .navigationTitle("Me")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func edit(_ section: ProfileSection) {
        editingDestination = ProfileEditingDestination(profile: profile, section: section)
    }
}

private struct ProfileOverviewSection<Content: View>: View {
    let title: LocalizedStringKey
    var trailingTitle: LocalizedStringKey?
    var showsChevron = false
    @ViewBuilder let content: Content

    init(
        title: LocalizedStringKey,
        trailingTitle: LocalizedStringKey? = nil,
        showsChevron: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.trailingTitle = trailingTitle
        self.showsChevron = showsChevron
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title).font(.headline)
                    Spacer()
                    if let trailingTitle {
                        Text(trailingTitle).font(.subheadline).foregroundStyle(.secondary)
                    }
                    if showsChevron {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                content
            }
            .padding(.vertical, 18)
            Divider()
        }
    }
}

private struct ProfileDetailSection<Content: View>: View {
    let title: LocalizedStringKey
    var trailingTitle: LocalizedStringKey?
    var edit: (() -> Void)?
    @ViewBuilder let content: Content

    init(
        title: LocalizedStringKey,
        trailingTitle: LocalizedStringKey? = nil,
        edit: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.trailingTitle = trailingTitle
        self.edit = edit
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(title).font(.headline)
                    Spacer()
                    if let trailingTitle {
                        Text(trailingTitle).font(.subheadline).foregroundStyle(.secondary)
                    }
                    if let edit {
                        Button("Edit", action: edit)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 20)
            Divider()
        }
    }
}

private struct ProfileGoals: View {
    let profile: ReflectionProfile

    var body: some View {
        VStack(spacing: 10) {
            ForEach(Array(profile.goals.enumerated()), id: \.offset) { index, goal in
                HStack(spacing: 10) {
                    Circle()
                        .fill(Color.secondary)
                        .frame(width: 6, height: 6)
                    Text(goal)
                        .font(.subheadline)
                    Spacer(minLength: 12)
                    if profile.goalHorizons.indices.contains(index) {
                        Text(profile.goalHorizons[index])
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

private struct ProfileObservationRows: View {
    let values: [String]

    var body: some View {
        if values.isEmpty {
            Text("Nothing added yet.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(values, id: \.self) { value in
                    HStack(alignment: .top, spacing: 10) {
                        Circle()
                            .fill(Color.secondary)
                            .frame(width: 5, height: 5)
                            .padding(.top, 7)
                        Text(value)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

private struct ProfileTag: View {
    let value: String

    var body: some View {
        Text(value)
            .font(.caption)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color(.secondarySystemFill), in: Capsule())
    }
}

private struct ProfileSectionEditorView: View {
    @Environment(\.dismiss) private var dismiss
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
