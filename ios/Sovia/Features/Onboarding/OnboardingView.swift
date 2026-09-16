import SwiftUI

struct OnboardingView: View {
    let onComplete: () -> Void

    var body: some View {
        NavigationStack {
            SessionView(
                startingPrompt: String(localized: "I want to understand who I am, what I want, and what I'm doing now."),
                isOnboarding: true,
                onComplete: onComplete
            )
        }
    }
}
