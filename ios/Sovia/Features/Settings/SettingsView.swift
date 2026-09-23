import SwiftUI
import SwiftData
import MessageUI
import RevenueCat
import UIKit
import UniformTypeIdentifiers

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
    @Environment(\.modelContext) private var modelContext
    @Environment(SubscriptionAccess.self) private var subscriptionAccess
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system.rawValue
    @State private var presentedSheet: SettingsSheet?
    @State private var presentedAlert: SettingsAlert?
    @State private var exportDocument = SoviaJSONDocument()
    @State private var showsExporter = false
    @State private var showsImporter = false
    @State private var isRestoring = false

    var body: some View {
        Form {
            subscriptionCard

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

            Section("Data") {
                Button {
                    exportData()
                } label: {
                    Label("Export Data", systemImage: "square.and.arrow.up")
                }

                Button {
                    showsImporter = true
                } label: {
                    Label("Import Data", systemImage: "square.and.arrow.down")
                }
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
                        presentedAlert = .mailUnavailable
                    }
                }

                Button {
                    Task { await restore() }
                } label: {
                    HStack {
                        Label("Restore Purchases", systemImage: "arrow.clockwise")
                        if isRestoring {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(isRestoring)
                .accessibilityIdentifier("settings.subscription.restore")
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
        .fileExporter(
            isPresented: $showsExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: exportFilename
        ) { result in
            if case .failure(let error) = result {
                presentedAlert = .message(
                    title: String(localized: "Couldn't Export Data"),
                    message: error.localizedDescription
                )
            }
        }
        .fileImporter(
            isPresented: $showsImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            prepareImport(result)
        }
        .alert(item: $presentedAlert) { alert in
            switch alert {
            case .mailUnavailable:
                Alert(
                    title: Text("Mail Unavailable"),
                    message: Text("No mail account is configured on this device. You can copy the support address instead."),
                    primaryButton: .default(Text("Copy Email")) {
                        UIPasteboard.general.string = AppLinks.supportEmail
                    },
                    secondaryButton: .cancel()
                )
            case .confirmImport(let pending):
                Alert(
                    title: Text("Import Data?"),
                    message: Text(importConfirmationMessage(pending.preview)),
                    primaryButton: .default(Text("Import")) {
                        importData(pending.data)
                    },
                    secondaryButton: .cancel()
                )
            case .message(let title, let message):
                Alert(title: Text(title), message: Text(message), dismissButton: .default(Text("OK")))
            }
        }
    }

    @ViewBuilder
    private var subscriptionCard: some View {
        if subscriptionAccess.hasPremium {
            Section("Subscription") {
                premiumRow

                if let entitlement = activeEntitlement,
                   let expirationDate = entitlement.expirationDate {
                    LabeledContent {
                        Text(expirationDate, format: .dateTime.year().month().day())
                            .foregroundStyle(.secondary)
                    } label: {
                        Label(
                            entitlement.willRenew ? "Renewal Date" : "Expiration Date",
                            systemImage: "clock"
                        )
                    }
                    .accessibilityIdentifier("settings.subscription.date")
                }
            }
        } else {
            upgradeCard
                .listRowInsets(.init())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
    }

    private var upgradeCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Unlock all of Sovia")
                    .font(.title2.weight(.semibold))

                Text("Think more clearly through personalized reflection and guidance.")
                    .font(.subheadline)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 3)
            }

            Button {
                subscriptionAccess.presentPaywall()
            } label: {
                Text(upgradeButtonTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(uiColor: .systemBackground))
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(.primary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.subscription.plans")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
    }

    private var premiumRow: some View {
        LabeledContent {
            Text("Premium")
                .foregroundStyle(.secondary)
        } label: {
            Label("Current Plan", systemImage: "sparkles")
        }
        .accessibilityIdentifier("settings.subscription.currentPlan")
    }

    private var exportFilename: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return "Sovia Backup \(formatter.string(from: .now))"
    }

    private func exportData() {
        do {
            exportDocument = SoviaJSONDocument(data: try SoviaDataTransfer.exportData(from: modelContext))
            showsExporter = true
        } catch {
            presentedAlert = .message(
                title: String(localized: "Couldn't Export Data"),
                message: error.localizedDescription
            )
        }
    }

    private func prepareImport(_ result: Result<[URL], Error>) {
        do {
            let urls = try result.get()
            guard let url = urls.first else { throw CocoaError(.fileNoSuchFile) }
            let canAccess = url.startAccessingSecurityScopedResource()
            defer { if canAccess { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url, options: .mappedIfSafe)
            let preview = try SoviaDataTransfer.preview(data: data)
            presentedAlert = .confirmImport(PendingDataImport(data: data, preview: preview))
        } catch {
            presentedAlert = .message(
                title: String(localized: "Couldn't Import Data"),
                message: error.localizedDescription
            )
        }
    }

    private func importData(_ data: Data) {
        do {
            let report = try SoviaDataTransfer.importData(data, into: modelContext)
            let message = String(localized: "Added \(report.added), updated \(report.updated), and ignored \(report.ignored) records.")
            presentedAlert = .message(title: String(localized: "Import Complete"), message: message)
        } catch {
            presentedAlert = .message(
                title: String(localized: "Couldn't Import Data"),
                message: error.localizedDescription
            )
        }
    }

    private func importConfirmationMessage(_ preview: DataImportPreview) -> String {
        var parts = [
            String(localized: "\(preview.memories) memories"),
            String(localized: "\(preview.actions) actions"),
        ]
        if preview.hasProfile {
            parts.append(String(localized: "profile"))
        }
        return String(localized: "This will add new records and overwrite matching records: \(parts.joined(separator: ", ")). Existing unmatched data will remain.")
    }

    private var upgradeButtonTitle: LocalizedStringKey {
        subscriptionAccess.isEligibleForTrial ? "Try 3 Days for Free" : "Explore Premium"
    }

    private var activeEntitlement: EntitlementInfo? {
        subscriptionAccess.customerInfo?.entitlements.active[SubscriptionAccess.entitlementIdentifier]
    }

    private func restore() async {
        isRestoring = true
        defer { isRestoring = false }
        switch await subscriptionAccess.restorePurchases() {
        case .restored:
            presentedAlert = .message(
                title: String(localized: "Purchases Restored"),
                message: String(localized: "Your subscription is active again.")
            )
        case .nothingToRestore:
            presentedAlert = .message(
                title: String(localized: "Nothing to Restore"),
                message: String(localized: "No active subscription was found for this App Store account.")
            )
        case .failed:
            presentedAlert = .message(
                title: String(localized: "Restore Failed"),
                message: String(localized: "Sovia couldn't restore purchases. Please try again.")
            )
        case .cancelled:
            break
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

private enum SettingsAlert: Identifiable {
    case mailUnavailable
    case confirmImport(PendingDataImport)
    case message(title: String, message: String)

    var id: String {
        switch self {
        case .mailUnavailable: "mail-unavailable"
        case .confirmImport(let pending): "confirm-import-\(pending.id)"
        case .message(let title, _): "message-\(title)"
        }
    }
}

enum AppLinks {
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
#Preview("Free") {
    NavigationStack { SettingsView() }
        .modelContainer(PreviewData.makeModelContainer())
        .environment(SubscriptionAccess.preview)
}

#Preview("Subscribed") {
    NavigationStack { SettingsView() }
        .modelContainer(PreviewData.makeModelContainer())
        .environment(SubscriptionAccess.premiumPreview)
}
#endif
