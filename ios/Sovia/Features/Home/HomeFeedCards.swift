import SwiftData
import SwiftUI

struct HomeFeedSection<Content: View>: View {
    let title: LocalizedStringKey
    private let content: Content

    init(title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(.headline, design: .serif).weight(.semibold))
                .foregroundStyle(.primary.opacity(0.82))
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 12) {
                content
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SoviaTaskCard: View {
    let task: SoviaTask
    let canStart: Bool
    let showsFreeStart: Bool
    let isReplacing: Bool
    let onStart: () -> Void
    let onReplace: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(task.displayTitle)
                .font(.system(.title2, design: .serif).weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            Text(task.displayDescription)
                .font(.body)
                .lineSpacing(4)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
                .accessibilityIdentifier("home.task.prompt.\(task.cadenceRawValue)")

            if canStart {
                HStack {
                    if task.canReplace {
                        Button(action: onReplace) {
                            if isReplacing {
                                ProgressView()
                            } else {
                                Label("Change", systemImage: "arrow.triangle.2.circlepath")
                            }
                        }
                        .buttonStyle(.plain)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .disabled(isReplacing)
                        .accessibilityLabel("Change this task")
                        .accessibilityIdentifier("home.task.replace")
                    }

                    Spacer(minLength: 12)

                    Button(action: onStart) {
                        HStack(spacing: 7) {
                            if showsFreeStart {
                                Text("Start for Free")
                            } else {
                                Text("Start")
                            }
                            Image(systemName: "arrow.right")
                        }
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 6)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .disabled(isReplacing)
                    .accessibilityLabel(showsFreeStart
                        ? String(localized: "Begin this task for free")
                        : String(localized: "Begin this task"))
                    .accessibilityIdentifier("home.task.start.\(task.cadenceRawValue)")
                }
                .padding(.top, 24)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .homeCardSurface(cornerRadius: 24)
    }
}

struct HomeReviewCard: View {
    @Environment(\.calendar) private var calendar
    let period: ReviewPeriod
    let content: ReviewContent?
    let today: Date
    let hasMemories: Bool
    let isGenerating: Bool
    let onGenerate: () -> Void

    private var prompt: LocalizedStringKey {
        if period.isDue(at: today, calendar: calendar) && !hasMemories {
            return "There are no memories to review this period."
        }
        return "Look back with Sovia."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(content?.title ?? period.kind.title)
                .font(.system(.title2, design: .serif).weight(.semibold))
                .foregroundStyle(.primary)

            if let content {
                Text(content.summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .padding(.top, 4)
                Label("Read review", systemImage: "arrow.right")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .padding(.top, 10)
            } else {
                Text(prompt)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                if period.isDue(at: today, calendar: calendar) && hasMemories {
                    HStack {
                        Spacer()
                        Button(action: onGenerate) {
                            if isGenerating {
                                Label("Creating review…", systemImage: "sparkles")
                            } else {
                                Label(period.kind.createTitle, systemImage: "sparkles")
                            }
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.capsule)
                        .disabled(isGenerating)
                        .accessibilityIdentifier("home.\(period.kind.rawValue)Review.create")
                    }
                    .padding(.top, 12)
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .homeCardSurface(cornerRadius: 24)
        .accessibilityIdentifier("home.\(period.kind.rawValue)Review")
    }
}

struct HomeActiveActionsCard: View {
    @Environment(\.locale) private var locale

    let items: [ActionItem]
    let relativeTo: Date

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.persistentModelID) { index, item in
                NavigationLink {
                    ActionDetailView(item: item)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.title)
                            .font(.system(.body, design: .serif).weight(.medium))
                            .lineLimit(2)

                        HStack(spacing: 4) {
                            Image(systemName: "calendar")
                            Text(RelativeDayText.format(item.dueDate, relativeTo: relativeTo, locale: locale))
                        }
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 18)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.action.active")

                if index < items.count - 1 {
                    Divider()
                        .padding(.leading, 22)
                        .padding(.trailing, 22)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .homeCardSurface(cornerRadius: 20)
        .accessibilityIdentifier("home.actions.active")
    }
}

struct HomeCompletedActionCard: View {
    let item: ActionItem

    var body: some View {
        Text(item.title)
            .font(.system(.body, design: .serif).weight(.medium))
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .homeCardSurface(cornerRadius: 20)
            .accessibilityIdentifier("home.action.completed")
    }
}

struct HomeMemoryCard: View {
    let entry: MemoryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(entry.title)
                .font(.system(.title3, design: .serif).weight(.semibold))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            if !entry.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(entry.summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .homeCardSurface(cornerRadius: 20)
        .accessibilityIdentifier("home.memory.\(entry.categoryRawValue)")
    }
}

private struct HomeCardSurface: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(cardBackground)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(cardBorder, lineWidth: 0.75)
            }
            .shadow(color: cardShadow, radius: 14, y: 6)
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var cardBackground: Color {
        colorScheme == .dark ? .white.opacity(0.055) : .white
    }

    private var cardBorder: Color {
        colorScheme == .dark ? .white.opacity(0.07) : .black.opacity(0.055)
    }

    private var cardShadow: Color {
        colorScheme == .dark ? .clear : .black.opacity(0.05)
    }
}

private extension View {
    func homeCardSurface(cornerRadius: CGFloat) -> some View {
        modifier(HomeCardSurface(cornerRadius: cornerRadius))
    }
}

#if DEBUG
#Preview("Exploration task · replaceable") {
    SoviaTaskCard(
        task: SoviaTask(
            title: "Explore what meaningful work means to me",
            userDescription: "Look at the tension between freedom and stability in your work.",
            prompt: "Explore what meaningful work means to the user. Ask one question at a time.",
            cadence: .oneTime
        ),
        canStart: true,
        showsFreeStart: false,
        isReplacing: false,
        onStart: {},
        onReplace: {}
    )
    .padding()
}

#Preview("Start Here · free start") {
    SoviaTaskCard(
        task: SoviaTask.onboardingTasks()[0],
        canStart: true,
        showsFreeStart: true,
        isReplacing: false,
        onStart: {},
        onReplace: {}
    )
    .padding()
    .environment(\.locale, Locale(identifier: "zh-Hans"))
}

#Preview("Start Here · free start used") {
    SoviaTaskCard(
        task: SoviaTask.onboardingTasks()[0],
        canStart: true,
        showsFreeStart: false,
        isReplacing: false,
        onStart: {},
        onReplace: {}
    )
    .padding()
    .environment(\.locale, Locale(identifier: "zh-Hans"))
}
#endif
