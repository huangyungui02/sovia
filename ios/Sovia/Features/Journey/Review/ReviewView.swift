import SwiftData
import SwiftUI

struct ReviewView: View {
    private struct DisplayReview: Identifiable {
        let review: Review
        let content: ReviewContent
        let period: ReviewPeriod

        var id: UUID { review.id }
    }

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query(sort: \Review.periodStart, order: .reverse) private var reviews: [Review]
    var query = ""

    private var visibleReviews: [DisplayReview] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return reviews.compactMap { review in
            guard let content = review.content,
                  let period = review.period(calendar: calendar) else { return nil }
            guard term.isEmpty || content.matches(term)
                    || period.formattedDateRange(locale: locale, calendar: calendar)
                        .localizedCaseInsensitiveContains(term)
                    || period.kind.title.localizedCaseInsensitiveContains(term) else { return nil }
            return DisplayReview(review: review, content: content, period: period)
        }
    }

    var body: some View {
        let displayedReviews = visibleReviews
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                Text("Reviews")
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .padding(.bottom, 12)
                    .accessibilityAddTraits(.isHeader)

                if reviews.isEmpty {
                    Text("Your reviews will appear here after you create them from Home.")
                        .foregroundStyle(.secondary)
                        .padding(.top, 12)
                } else if displayedReviews.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No matching reviews")
                            .font(.system(.title3, design: .serif).weight(.medium))
                        Text("Try a different keyword.")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 36)
                }

                ForEach(displayedReviews) { item in
                    NavigationLink {
                        ReviewDetailView(review: item.review, period: item.period)
                    } label: {
                        reviewRow(content: item.content, period: item.period)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)
            .padding(.bottom, 96)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func reviewRow(content: ReviewContent, period: ReviewPeriod) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(period.kind.title) · \(period.formattedDateRange(locale: locale, calendar: calendar))")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(content.title)
                .font(.system(.title3, design: .serif).weight(.medium))
                .foregroundStyle(.primary)
            Text(content.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color(.tertiarySystemFill).opacity(0.5), in: RoundedRectangle(cornerRadius: 20))
    }
}
