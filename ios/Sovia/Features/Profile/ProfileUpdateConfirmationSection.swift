import SwiftUI

struct ProfileUpdateConfirmationSection: View {
    let patch: ProfilePatch
    @Binding var isApproved: Bool
    let toggleAccessibilityIdentifier: String

    @ViewBuilder var body: some View {
        if patch.hasChanges {
            Divider()
            VStack(alignment: .leading, spacing: 24) {
                Text("Update personal profile")
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 24) {
                    ForEach(Array(patch.suggestions.enumerated()), id: \.offset) { _, suggestion in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(suggestion.title)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(suggestion.details)
                                .font(.body)
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                Toggle("Save to my profile", isOn: $isApproved)
                    .font(.body)
                    .tint(Color.primary.opacity(0.65))
                    .padding(.top, 8)
                    .accessibilityIdentifier(toggleAccessibilityIdentifier)
            }
        }
    }
}
