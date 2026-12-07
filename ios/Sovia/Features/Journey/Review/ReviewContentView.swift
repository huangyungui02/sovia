import SwiftUI

struct ReviewContentView: View {
    let content: ReviewContent
    let period: ReviewPeriod

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            VStack(alignment: .leading, spacing: 12) {
                Text(content.title)
                    .font(.system(.largeTitle, design: .serif).weight(.semibold))
                Text(period.formattedDateRange())
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Text(content.summary)
                .font(.body)
                .lineSpacing(6)
            reviewSection("Highlights", items: content.highlights)
            reviewSection("Patterns", items: content.patterns)
            reviewSection("Changes", items: content.changes)
            reviewSection("Insights", items: content.insights)
            reviewSection("Next focus", items: content.nextFocus)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func reviewSection(_ title: LocalizedStringKey, items: [ReviewItem]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 18) {
                Text(title)
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.title).font(.headline)
                        Text(item.content)
                            .foregroundStyle(.secondary)
                            .lineSpacing(4)
                    }
                }
            }
        }
    }
}
