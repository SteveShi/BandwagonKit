import AppKit
import SwiftUI
import BandwagonCore

final class BandwagonAppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        let rawAppearance = UserDefaults.standard.string(forKey: "appAppearance") ?? AppAppearance.system.rawValue
        (AppAppearance(rawValue: rawAppearance) ?? .system).apply()

        let rawLanguage = UserDefaults.standard.string(forKey: "appLanguage") ?? AppLanguage.system.rawValue
        (AppLanguage(rawValue: rawLanguage) ?? .system).apply()
    }
}

@main
struct BandwagonKitApp: App {
    @NSApplicationDelegateAdaptor(BandwagonAppDelegate.self) private var appDelegate
    @State private var accountStore = AccountStore()
    @State private var managers: [UUID: VPSManager] = [:]
    @State private var pollingService = PollingService()
    @State private var showAddServerSheet = false
    @State private var editingAccount: VPSAccount?
    @State private var showWhatsNewSheet = false
    @State private var refreshNonce = 0

    @AppStorage("autoRefreshInterval") private var autoRefreshInterval: Double = 30.0
    @AppStorage("appAppearance") private var appAppearanceRaw: String = AppAppearance.system.rawValue
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguage.system.rawValue

    private var selectedAppearance: AppAppearance {
        AppAppearance(rawValue: appAppearanceRaw) ?? .system
    }

    private var selectedLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageRaw) ?? .system
    }

    private var activeManager: VPSManager? {
        guard let selectedID = accountStore.selectedAccountID else { return nil }
        return managers[selectedID]
    }

    var body: some Scene {
        Window("BandwagonKit", id: "main") {
            NavigationSplitView {
                SidebarView(
                    accountStore: accountStore,
                    managers: managers,
                    onSelectAccount: { _ in
                        syncManagers()
                        restartPolling()
                    },
                    onEditAccount: { account in
                        editingAccount = account
                    },
                    onDeleteAccount: { account in
                        deleteAccount(account)
                    }
                )
                .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 280)
            } detail: {
                MainContentView(
                    manager: activeManager,
                    hasAnyServer: !accountStore.accounts.isEmpty,
                    refreshNonce: refreshNonce,
                    onAddServer: { showAddServerSheet = true }
                )
            }
            .frame(minWidth: 1140, minHeight: 580)
            .environment(\.locale, selectedLanguage.locale)
            .sheet(isPresented: $showAddServerSheet) {
                AddVPSView(accountStore: accountStore) { added in
                    accountStore.selectedAccountID = added.id
                    syncManagers()
                    restartPolling()
                }
                .environment(\.locale, selectedLanguage.locale)
            }
            .sheet(item: $editingAccount) { account in
                EditVPSView(
                    account: account,
                    accountStore: accountStore,
                    manager: managers[account.id]
                ) { _ in
                    syncManagers()
                    restartPolling()
                }
                .environment(\.locale, selectedLanguage.locale)
            }
            .sheet(isPresented: $showWhatsNewSheet) {
                WhatsNewSheetView()
                    .environment(\.locale, selectedLanguage.locale)
            }
            .onChange(of: accountStore.selectedAccountID) { _, _ in
                syncManagers()
                restartPolling()
            }
            .onChange(of: autoRefreshInterval) { _, _ in
                restartPolling()
            }
            .onChange(of: appAppearanceRaw) { _, _ in
                selectedAppearance.apply()
                DispatchQueue.main.async {
                    selectedAppearance.apply()
                }
            }
            .onChange(of: appLanguageRaw) { _, _ in
                selectedLanguage.apply()
            }
            .onAppear {
                selectedAppearance.apply()
                selectedLanguage.apply()
                DispatchQueue.main.async {
                    selectedAppearance.apply()
                }
                syncManagers()
                restartPolling()
            }
        }
        .defaultSize(width: 1160, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Server…") {
                    showAddServerSheet = true
                }
                .keyboardShortcut("n", modifiers: .command)
            }

            // About menu additions: only system About and Sparkle "Check for Updates…"
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") {
                    NotificationCenter.default.post(name: NSNotification.Name("CheckForUpdatesRequested"), object: nil)
                }
            }

            CommandGroup(after: .toolbar) {
                Button("Refresh") {
                    refreshNonce += 1
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(activeManager == nil)

                Divider()

                Picker("Appearance", selection: $appAppearanceRaw) {
                    ForEach(AppAppearance.allCases) { appearance in
                        Text(appearance.localizedTitleKey).tag(appearance.rawValue)
                    }
                }

                Picker("Language", selection: $appLanguageRaw) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.localizedTitleKey).tag(language.rawValue)
                    }
                }
            }

            // Help menu: WhatsNewSheetView entry exclusively here
            CommandGroup(replacing: .help) {
                Button("What's New in BandwagonKit") {
                    showWhatsNewSheet = true
                }
            }
        }

        Settings {
            SettingsView()
                .environment(\.locale, selectedLanguage.locale)
        }
    }

    private func syncManagers() {
        let validIDs = Set(accountStore.accounts.map(\.id))
        managers = managers.filter { validIDs.contains($0.key) }

        for account in accountStore.accounts where managers[account.id] == nil {
            if let apiKey = accountStore.getApiKey(for: account.veid) {
                managers[account.id] = VPSManager(account: account, apiKey: apiKey)
            }
        }
    }

    private func deleteAccount(_ account: VPSAccount) {
        managers.removeValue(forKey: account.id)
        accountStore.deleteAccount(id: account.id)
        syncManagers()
        restartPolling()
    }

    private func restartPolling() {
        pollingService.stopPolling()
        guard let manager = activeManager, autoRefreshInterval > 0 else { return }
        pollingService.intervalSeconds = autoRefreshInterval
        pollingService.isEnabled = true
        pollingService.startPolling(with: manager)
    }
}
