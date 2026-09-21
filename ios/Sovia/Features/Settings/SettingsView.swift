import SwiftUI
import MessageUI
import UIKit

enum AppAppearance: String, CaseIterable, Identifiable {
    static let storageKey = "appAppearance"

    case system
    case light
    case dark

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

struct SettingsView: View {
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system.rawValue
    @State private var presentedSheet: SettingsSheet?
    @State private var showsMailUnavailable = false

    var body: some View {
        Form {
            Section("Appearance") {
                Picker(selection: $appearance) {
                    ForEach(AppAppearance.allCases) { option in
                        Text(option.title).tag(option.rawValue)
                    }
                } label: {
                    Label("Color Scheme", systemImage: "circle.lefthalf.filled")
                }
                .pickerStyle(.navigationLink)
            }

            Section("Legal") {
                destinationButton("Terms of Service", systemImage: "doc.text") {
                    presentedSheet = .browser(AppLinks.terms)
                }
                destinationButton("Privacy Policy", systemImage: "hand.raised") {
                    presentedSheet = .browser(AppLinks.privacy)
                }
            }

            Section("Support") {
                destinationButton("Send Feedback", systemImage: "envelope") {
                    if MFMailComposeViewController.canSendMail() {
                        presentedSheet = .feedback
                    } else {
                        showsMailUnavailable = true
                    }
                }
            }

            Section("About") {
                LabeledContent {
                    Text(AppVersion.display)
                } label: {
                    Label("Version", systemImage: "info.circle")
                }
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $presentedSheet) { destination in
            switch destination {
            case .browser(let url):
                InAppBrowser(url: url) { presentedSheet = nil }
                    .ignoresSafeArea()
            case .feedback:
                MailComposeView(
                    recipient: AppLinks.supportEmail,
                    subject: "Sovia Feedback",
                    body: "\n\nSovia \(AppVersion.display)"
                ) { presentedSheet = nil }
                    .ignoresSafeArea()
            }
        }
        .alert("Mail Unavailable", isPresented: $showsMailUnavailable) {
            Button("Copy Email") { UIPasteboard.general.string = AppLinks.supportEmail }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("No mail account is configured on this device. You can copy the support address instead.")
        }
    }

    private func destinationButton(
        _ title: LocalizedStringKey,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Label(title, systemImage: systemImage)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
    }
}

private enum SettingsSheet: Identifiable {
    case browser(URL)
    case feedback

    var id: String {
        switch self {
        case .browser(let url): "browser-\(url.absoluteString)"
        case .feedback: "feedback"
        }
    }
}

private enum AppLinks {
    static let terms = URL(string: "https://sovia.echoversa.com/terms")!
    static let privacy = URL(string: "https://sovia.echoversa.com/privacy")!
    static let supportEmail = "support@echoversa.com"
}

private enum AppVersion {
    static var display: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "\(version) (\(build))"
    }
}

#if DEBUG
#Preview {
    NavigationStack { SettingsView() }
}
#endif
