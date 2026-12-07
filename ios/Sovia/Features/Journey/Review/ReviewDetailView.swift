import SwiftData
import SwiftUI

struct ReviewDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let review: Review
    let period: ReviewPeriod
    @State private var showDeleteConfirmation = false
    @State private var deleteError: String?

    var body: some View {
        ScrollView {
            if let content = review.content {
                ReviewContentView(content: content, period: period)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 28)
            }
        }
        .navigationTitle(period.kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Delete review", systemImage: "trash", role: .destructive) {
                        showDeleteConfirmation = true
                    }
                } label: {
                    Label("Review actions", systemImage: "ellipsis")
                }
            }
        }
        .confirmationDialog("Delete this review?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { deleteReview() }
        }
        .alert("Couldn't delete review", isPresented: Binding(
            get: { deleteError != nil },
            set: { if !$0 { deleteError = nil } }
        )) {
            Button("OK", role: .cancel) { deleteError = nil }
        } message: {
            Text(deleteError ?? "")
        }
    }

    private func deleteReview() {
        do {
            modelContext.delete(review)
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            deleteError = error.localizedDescription
        }
    }
}

#if DEBUG
#Preview("Weekly review · Detail") {
    let fixture = PreviewData.makeReviewPreview(kind: .weekly)
    NavigationStack { ReviewDetailView(review: fixture.review, period: fixture.period) }
        .modelContainer(fixture.container)
}

#Preview("Monthly review · Detail") {
    let fixture = PreviewData.makeReviewPreview(kind: .monthly)
    NavigationStack { ReviewDetailView(review: fixture.review, period: fixture.period) }
        .modelContainer(fixture.container)
}

#Preview("Yearly review · Detail") {
    let fixture = PreviewData.makeReviewPreview(kind: .yearly)
    NavigationStack { ReviewDetailView(review: fixture.review, period: fixture.period) }
        .modelContainer(fixture.container)
}
#endif
