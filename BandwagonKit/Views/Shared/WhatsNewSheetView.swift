import AppKit
import SwiftUI

public struct WhatsNewFeatureItem: Identifiable, Sendable {
    public var id: String { titleKey }
    public let icon: String
    public let iconColor: Color
    public let titleKey: String
    public let descriptionKey: String

    public init(icon: String, iconColor: Color, titleKey: String, descriptionKey: String) {
        self.icon = icon
        self.iconColor = iconColor
        self.titleKey = titleKey
        self.descriptionKey = descriptionKey
    }
}

public struct WhatsNewSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguage.system.rawValue

    private var currentLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageRaw) ?? .system
    }

    private let features: [WhatsNewFeatureItem] = [
        WhatsNewFeatureItem(
            icon: "macwindow",
            iconColor: .accentColor,
            titleKey: "Native macOS Workspace",
            descriptionKey: "Unified toolbar navigation, clean grouped panels, and adaptive light and dark themes."
        ),
        WhatsNewFeatureItem(
            icon: "server.rack",
            iconColor: .blue,
            titleKey: "Multi-VPS Management",
            descriptionKey: "Monitor multiple BandwagonHost servers with real-time status and usage gauges."
        ),
        WhatsNewFeatureItem(
            icon: "terminal",
            iconColor: .green,
            titleKey: "One-Click SSH",
            descriptionKey: "Launch Terminal.app, iTerm2, Ghostty, MacSSH, or your own custom terminal command."
        )
    ]

    private var versionLabel: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return currentLanguage.localizedFormat("Version %@ (%@)", short, build)
    }

    public init() {}

    public var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 64, height: 64)
                    .padding(.bottom, 4)

                Text("What's New in BandwagonKit")
                    .font(.title2.weight(.semibold))

                Text(versionLabel)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .padding(.top, 8)

            VStack(alignment: .leading, spacing: 18) {
                ForEach(features) { feature in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: feature.icon)
                            .font(.title3)
                            .foregroundStyle(feature.iconColor)
                            .frame(width: 28, height: 28)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(LocalizedStringKey(feature.titleKey))
                                .font(.headline)

                            Text(LocalizedStringKey(feature.descriptionKey))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)

            Spacer(minLength: 8)

            Button {
                dismiss()
            } label: {
                Text("Continue")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .padding(28)
        .frame(width: 460, height: 470)
    }
}
