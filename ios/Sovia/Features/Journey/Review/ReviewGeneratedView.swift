import SwiftData
import SwiftUI

struct ReviewGeneratedView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [ReflectionProfile]
    @State private var approveProfileUpdates = true
    @State private var saveError: String?

    let generation: ReviewGeneration
    let period: ReviewPeriod

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                    ReviewContentView(content: generation.review, period: period)

                    ProfileUpdateConfirmationSection(
                        patch: generation.profilePatch,
                        isApproved: $approveProfileUpdates,
                        toggleAccessibilityIdentifier: "review.approveProfileUpdates"
                    )
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 28)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) { confirmationButton }
            .navigationTitle(period.kind.title)
            .navigationBarTitleDisplayMode(.inline)
        }
        .interactiveDismissDisabled()
        .alert("Couldn't update profile", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) { saveError = nil }
        } message: {
            Text(saveError ?? "")
        }
    }

    private var confirmationButton: some View {
        Button { finish() } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.right")
                Text("Done")
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .padding(.horizontal, 24)
        .padding(.top, 16)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity)
        .background(.background)
    }

    private func finish() {
        guard approveProfileUpdates, generation.profilePatch.hasChanges else {
            dismiss()
            return
        }
        do {
            let profile = profiles.first ?? ReflectionProfile()
            if profile.modelContext == nil { modelContext.insert(profile) }
            profile.apply(generation.profilePatch)
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            saveError = error.localizedDescription
        }
    }
}

#if DEBUG
#Preview("Weekly review · Profile confirmation") {
    let fixture = PreviewData.makeReviewPreview(kind: .weekly)
    let patch = try! JSONDecoder().decode(ProfilePatch.self, from: Data("""
    {"current_focus_to_add":["Explore a realistic path toward illustration"],"patterns_to_add":["Drawing often helps me feel calmer after demanding workdays"]}
    """.utf8))
    return ReviewGeneratedView(
        generation: ReviewGeneration(review: fixture.review.content!, profilePatch: patch),
        period: fixture.period
    )
    .modelContainer(fixture.container)
}

#Preview("Monthly review · Profile confirmation") {
    let fixture = PreviewData.makeReviewPreview(kind: .monthly)
    let patch = try! JSONDecoder().decode(ProfilePatch.self, from: Data("""
    {"current_focus_to_add":["Explore a realistic path toward illustration"]}
    """.utf8))
    return ReviewGeneratedView(
        generation: ReviewGeneration(review: fixture.review.content!, profilePatch: patch),
        period: fixture.period
    )
    .modelContainer(fixture.container)
}

#Preview("Yearly review · Profile confirmation") {
    let fixture = PreviewData.makeReviewPreview(kind: .yearly)
    let patch = try! JSONDecoder().decode(ProfilePatch.self, from: Data("""
    {"current_focus_to_add":["Explore a sustainable path toward creative work"]}
    """.utf8))
    return ReviewGeneratedView(
        generation: ReviewGeneration(review: fixture.review.content!, profilePatch: patch),
        period: fixture.period
    )
    .modelContainer(fixture.container)
}
#endif
