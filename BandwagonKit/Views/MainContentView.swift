import SwiftUI
import BandwagonCore

public enum ServerTab: String, CaseIterable, Identifiable {
    case dashboard = "Overview"
    case snapshots = "Snapshots"
    case migration = "Migration"
    case system = "System"
    case network = "Network"
    case security = "Security"

    public var id: String { rawValue }
}

public struct MainContentView: View {
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguage.system.rawValue
    @AppStorage("preferredTerminal") private var preferredTerminal: String = TerminalAppType.terminal.rawValue

    public let manager: VPSManager?
    public let hasAnyServer: Bool
    public let refreshNonce: Int
    public let onAddServer: () -> Void

    @State private var selectedTab: ServerTab = .dashboard
    @State private var showForceStopAlert = false
    @State private var isRefreshingTab = false

    private var currentLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageRaw) ?? .system
    }

    private var selectedTerminalType: TerminalAppType {
        TerminalAppType(rawValue: preferredTerminal) ?? .terminal
    }

    public init(
        manager: VPSManager?,
        hasAnyServer: Bool = false,
        refreshNonce: Int = 0,
        onAddServer: @escaping () -> Void = {}
    ) {
        self.manager = manager
        self.hasAnyServer = hasAnyServer
        self.refreshNonce = refreshNonce
        self.onAddServer = onAddServer
    }

    public var body: some View {
        Group {
            if let manager {
                activeServerView(for: manager)
            } else {
                emptyStateView
            }
        }
        .onChange(of: selectedTab) { _, _ in
            manager?.clearFeedback()
        }
        .onChange(of: refreshNonce) { _, _ in
            guard let manager else { return }
            Task { await refreshCurrentTab(for: manager) }
        }
    }

    @ViewBuilder
    private func activeServerView(for manager: VPSManager) -> some View {
        VStack(spacing: 0) {
            if let banner = VPSFeedbackPresenter.message(for: manager, language: currentLanguage) {
                FeedbackBanner(
                    message: banner.text,
                    isError: banner.isError,
                    onDismiss: { manager.clearFeedback() }
                )
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 4)
            }

            tabContent(for: manager)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle(manager.account.name)
        .navigationSubtitle(subtitleText(for: manager))
        .task(id: manager.id) {
            if manager.serviceInfo == nil {
                await manager.refreshAll()
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Section", selection: $selectedTab) {
                    ForEach(ServerTab.allCases) { tab in
                        Text(LocalizedStringKey(tab.rawValue)).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Menu {
                    ForEach(TerminalAppType.allCases) { terminal in
                        Button {
                            preferredTerminal = terminal.rawValue
                            launchSSH(for: manager, terminal: terminal)
                        } label: {
                            HStack {
                                Text(LocalizedStringKey(terminal.rawValue))
                                if preferredTerminal == terminal.rawValue {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    Label("Open SSH", systemImage: "terminal")
                } primaryAction: {
                    launchSSH(for: manager, terminal: selectedTerminalType)
                }
                .disabled(manager.ipAddress == "—")
                .help("Open SSH")

                Menu {
                    Button {
                        Task { await manager.start() }
                    } label: {
                        Label("Start", systemImage: "play.fill")
                    }
                    .disabled(manager.isRunning || manager.isPerformingAction)

                    Button {
                        Task { await manager.stop() }
                    } label: {
                        Label("Stop", systemImage: "stop.fill")
                    }
                    .disabled(!manager.isRunning || manager.isPerformingAction)

                    Button {
                        Task { await manager.restart() }
                    } label: {
                        Label("Restart", systemImage: "arrow.clockwise")
                    }
                    .disabled(!manager.isRunning || manager.isPerformingAction)

                    Divider()

                    Button(role: .destructive) {
                        showForceStopAlert = true
                    } label: {
                        Label("Force Stop…", systemImage: "bolt.slash")
                    }
                    .disabled(!manager.isRunning || manager.isPerformingAction)
                } label: {
                    Label("Power", systemImage: "power")
                }
                .disabled(manager.isPerformingAction)
                .help("Power Controls")

                Button {
                    Task { await refreshCurrentTab(for: manager) }
                } label: {
                    if manager.isRefreshing || isRefreshingTab {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                }
                .disabled(manager.isRefreshing || isRefreshingTab)
                .help("Refresh")

                Button(action: onAddServer) {
                    Label("Add Server", systemImage: "plus")
                }
                .help("Add Server")
            }
        }
        .alert("Force Stop Server?", isPresented: $showForceStopAlert) {
            Button("Force Stop", role: .destructive) {
                Task { await manager.forceStop() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Force stopping may cause unsaved data loss. Are you sure?")
        }
    }

    @ViewBuilder
    private func tabContent(for manager: VPSManager) -> some View {
        switch selectedTab {
        case .dashboard:
            DashboardView(manager: manager)
        case .snapshots:
            SnapshotsView(manager: manager)
        case .migration:
            MigrationView(manager: manager)
        case .system:
            SystemView(manager: manager)
        case .network:
            NetworkView(manager: manager)
        case .security:
            SecurityView(manager: manager)
        }
    }

    private var emptyStateView: some View {
        ContentUnavailableView {
            Label(
                hasAnyServer ? "No Server Selected" : "No Servers",
                systemImage: "server.rack"
            )
        } description: {
            Text(
                hasAnyServer
                    ? "Select a server from the sidebar."
                    : "Add a BandwagonHost VPS with your VEID and API Key to monitor and manage it."
            )
        } actions: {
            if !hasAnyServer {
                Button("Add Server…", action: onAddServer)
                    .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("BandwagonKit")
        .navigationSubtitle("")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: onAddServer) {
                    Label("Add Server", systemImage: "plus")
                }
                .help("Add Server")
            }
        }
    }

    private func subtitleText(for manager: VPSManager) -> String {
        if manager.ipAddress != "—", manager.nodeLocation != "—" {
            return "\(manager.ipAddress) · \(manager.nodeLocation)"
        }
        if manager.ipAddress != "—" {
            return manager.ipAddress
        }
        return currentLanguage.localizedFormat("VEID %@", manager.account.veid)
    }

    private func launchSSH(for manager: VPSManager, terminal: TerminalAppType) {
        guard manager.ipAddress != "—" else { return }
        TerminalLauncher.shared.launchSSH(
            host: manager.ipAddress,
            port: manager.sshPort,
            user: "root",
            terminal: terminal
        )
    }

    private func refreshCurrentTab(for manager: VPSManager) async {
        isRefreshingTab = true
        defer { isRefreshingTab = false }

        await manager.refreshAll()
        switch selectedTab {
        case .dashboard, .network:
            break
        case .snapshots:
            await manager.loadSnapshots()
        case .migration:
            await manager.loadMigrationLocations()
        case .system:
            await manager.loadAvailableOS()
        case .security:
            async let rateTask: () = manager.loadRateLimitStatus()
            async let keysTask: () = manager.loadSshKeys()
            async let logsTask: () = manager.loadAuditLogs()
            _ = await (rateTask, keysTask, logsTask)
        }
    }
}
