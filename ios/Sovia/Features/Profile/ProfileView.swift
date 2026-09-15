import SwiftData
import SwiftUI

struct ProfileView: View {
    @Query private var profiles: [ReflectionProfile]
    @State private var editingProfile: ReflectionProfile?

    var body: some View {
        ScrollView {
            if let profile = profiles.first {
                VStack(alignment: .leading, spacing: 24) {
                    hero
                    profileSection("Current chapter", edit: { editingProfile = profile }) {
                        Text(profile.chapter).font(.title3.weight(.semibold))
                        Text(profile.chapterDetail).font(.subheadline).foregroundStyle(.secondary)
                    }
                    profileSection("What matters to me", edit: { editingProfile = profile }) {
                        FlowLayout(spacing: 8) {
                            ForEach(profile.matters, id: \.self) { value in
                                Text(value)
                                    .font(.caption)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Color(.secondarySystemFill), in: Capsule())
                            }
                        }
                    }
                    profileSection("Long-term goals", edit: { editingProfile = profile }) {
                        ForEach(profile.goals, id: \.self) { value in ProfileLine(value: value) }
                    }
                    profileSection("Current tensions", edit: { editingProfile = profile }) {
                        ForEach(profile.tensions, id: \.self) { value in ProfileLine(value: value) }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 28)
            } else {
                ProgressView().padding(.top, 100)
            }
        }
        .navigationTitle("Me")
        .toolbar {
            if let profile = profiles.first {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { editingProfile = profile }) {
                        Label("Edit profile", systemImage: "gearshape")
                    }
                }
            }
        }
        .sheet(item: $editingProfile) { profile in EditProfileView(profile: profile) }
    }

    private var hero: some View {
        ZStack(alignment: .bottomTrailing) {
            MountainArtwork(palette: 2).frame(height: 190)
            LinearGradient(colors: [.clear, .black.opacity(0.68)], startPoint: .center, endPoint: .bottom)
            Text("A work in progress.\nAnd that's enough.")
                .font(.title3.weight(.medium)).foregroundStyle(.white).multilineTextAlignment(.trailing).padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func profileSection<Content: View>(_ title: LocalizedStringKey, edit: @escaping () -> Void, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Button("Edit", action: edit).font(.caption)
            }
            content()
        }
    }
}

private struct ProfileLine: View {
    let value: String
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle().stroke(Color.secondary, lineWidth: 1).frame(width: 18, height: 18)
            Text(value).font(.subheadline).foregroundStyle(.secondary)
        }
    }
}

private struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var profile: ReflectionProfile

    var body: some View {
        NavigationStack {
            Form {
                Section("Current chapter") {
                    TextField("Chapter", text: $profile.chapter)
                    TextField("Description", text: $profile.chapterDetail, axis: .vertical)
                }
                Section("What matters") {
                    TextField("Comma-separated values", text: Binding(
                        get: { profile.matters.joined(separator: ", ") },
                        set: { profile.matters = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
                    ), axis: .vertical)
                }
            }
            .navigationTitle("Edit profile")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

private struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrange(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(proposal: ProposedViewSize(width: bounds.width, height: proposal.height), subviews: subviews)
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
