import AppKit
import SwiftUI
import UniformTypeIdentifiers
import BandwagonCore

public struct SettingsView: View {
    @AppStorage("appAppearance") private var appAppearanceRaw: String = AppAppearance.system.rawValue
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguage.system.rawValue
    @AppStorage("preferredTerminal") private var preferredTerminal: String = TerminalAppType.terminal.rawValue
    @AppStorage("customTerminalCommand") private var customTerminalCommand: String = ""
    @AppStorage("autoRefreshInterval") private var autoRefreshInterval: Double = 30.0

    private var windowHeight: CGFloat {
        preferredTerminal == TerminalAppType.custom.rawValue ? 510 : 410
    }

    public init() {}

    public var body: some View {
        TabView {
            GeneralSettingsTab(
                appAppearanceRaw: $appAppearanceRaw,
                appLanguageRaw: $appLanguageRaw,
                preferredTerminal: $preferredTerminal,
                customTerminalCommand: $customTerminalCommand,
                autoRefreshInterval: $autoRefreshInterval
            )
            .tabItem {
                Label("General", systemImage: "gearshape")
            }

            AboutSettingsTab()
                .tabItem {
                    Label("About", systemImage: "info.circle")
                }
        }
        .frame(width: 500, height: windowHeight)
    }
}

private struct GeneralSettingsTab: View {
    @Binding var appAppearanceRaw: String
    @Binding var appLanguageRaw: String
    @Binding var preferredTerminal: String
    @Binding var customTerminalCommand: String
    @Binding var autoRefreshInterval: Double

    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Theme", selection: $appAppearanceRaw) {
                    ForEach(AppAppearance.allCases) { appearance in
                        Text(appearance.localizedTitleKey).tag(appearance.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: appAppearanceRaw) { _, newValue in
                    (AppAppearance(rawValue: newValue) ?? .system).apply()
                }
            }

            Section {
                Picker("Display Language", selection: $appLanguageRaw) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.localizedTitleKey).tag(language.rawValue)
                    }
                }
                .onChange(of: appLanguageRaw) { _, newValue in
                    (AppLanguage(rawValue: newValue) ?? .system).apply()
                }
            } header: {
                Text("Language")
            } footer: {
                Text("Some system menu bar items update after restarting the app.")
            }

            Section("Terminal") {
                Picker("Preferred Terminal", selection: $preferredTerminal) {
                    ForEach(TerminalAppType.allCases) { terminal in
                        Text(LocalizedStringKey(terminal.rawValue)).tag(terminal.rawValue)
                    }
                }

                if preferredTerminal == TerminalAppType.custom.rawValue {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Custom Command")

                        TextField(
                            "Custom Command",
                            text: $customTerminalCommand,
                            prompt: Text(CustomTerminalCommandBuilder.defaultPlaceholder)
                        )
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .font(.callout.monospaced())
                    }

                    HStack(spacing: 8) {
                        Text("Tokens: {user}, {host}, {port}")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Spacer()

                        Button("Choose App…", action: chooseApplication)
                            .controlSize(.small)
                    }
                }
            }

            Section("Polling") {
                Picker("Auto-Refresh Interval", selection: $autoRefreshInterval) {
                    Text("15 seconds").tag(15.0)
                    Text("30 seconds").tag(30.0)
                    Text("60 seconds").tag(60.0)
                    Text("Disabled").tag(0.0)
                }
            }
        }
        .formStyle(.grouped)
    }

    @MainActor
    private func chooseApplication() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")

        if panel.runModal() == .OK, let url = panel.url {
            customTerminalCommand = CustomTerminalCommandBuilder.suggestedTemplate(forApplicationURL: url)
        }
    }
}

private struct AboutSettingsTab: View {
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguage.system.rawValue

    private var currentLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageRaw) ?? .system
    }

    private var versionSummary: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return currentLanguage.localizedFormat("Version %@ (%@)", short, build)
    }

    var body: some View {
        VStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 64, height: 64)

            Text("BandwagonKit")
                .font(.title2.weight(.semibold))

            Text(versionSummary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .monospacedDigit()

            Button("Check for Updates…") {
                NotificationCenter.default.post(name: NSNotification.Name("CheckForUpdatesRequested"), object: nil)
            }
            .buttonStyle(.bordered)
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }
}
