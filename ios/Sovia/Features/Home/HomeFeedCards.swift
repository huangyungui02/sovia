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
    let onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(task.displayTitle)
                .font(.system(.title2, design: .serif).weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            Text(taskDescription)
                .font(.body)
                .lineSpacing(4)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
                .accessibilityIdentifier("home.task.prompt.\(task.cadenceRawValue)")

            if canStart {
                Button(action: onStart) {
                    HStack(spacing: 7) {
                        Text("Start")
                        Image(systemName: "arrow.right")
                    }
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 6)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .accessibilityLabel(String(localized: "Begin this task"))
                .accessibilityIdentifier("home.task.start.\(task.cadenceRawValue)")
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 24)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .homeCardSurface(cornerRadius: 24)
    }

    private var taskDescription: String {
        switch task.cadence {
        case .oneTime:
            String(localized: "Take a little time to explore this part of yourself with Sovia.")
        case .daily:
            String(localized: "What happened today? How are you right now?")
        case .weekly:
            String(localized: "What kept showing up this week?")
        case .monthly:
            String(localized: "What has been changing for you lately?")
        case .yearly:
            String(localized: "Who have you become over the past year?")
        }
    }
}

struct HomeActiveActionsCard: View {
    let items: [ActionItem]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.persistentModelID) { index, item in
                NavigationLink {
                    ActionDetailView(item: item)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 16) {
                        Text(verbatim: "\(index + 1)")
                            .font(.system(.caption, design: .serif))
                            .foregroundStyle(.tertiary)
                            .monospacedDigit()
                            .frame(width: 18, alignment: .leading)

                        Text(item.title)
                            .font(.system(.body, design: .serif).weight(.medium))
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 18)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.action.active")

                if index < items.count - 1 {
                    Divider()
                        .padding(.leading, 56)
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
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(item.completionDate, format: .dateTime.hour().minute())
                .font(.system(.caption, design: .serif))
                .foregroundStyle(.tertiary)
                .monospacedDigit()
                .frame(width: 44, alignment: .leading)

            Text(item.title)
                .font(.system(.body, design: .serif).weight(.medium))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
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
        colorScheme == .dark ? Color(uiColor: .secondarySystemBackground) : .white
    }

    private var cardBorder: Color {
        colorScheme == .dark ? .white.opacity(0.12) : .black.opacity(0.055)
    }

    private var cardShadow: Color {
        colorScheme == .dark ? .black.opacity(0.32) : .black.opacity(0.05)
    }
}

private extension View {
    func homeCardSurface(cornerRadius: CGFloat) -> some View {
        modifier(HomeCardSurface(cornerRadius: cornerRadius))
    }
}
