import AppKit
import SwiftUI
import BandwagonCore

public struct SidebarView: View {
    public let accountStore: AccountStore
    public let managers: [UUID: VPSManager]
    public let onSelectAccount: (VPSAccount?) -> Void
    public let onEditAccount: (VPSAccount) -> Void
    public let onDeleteAccount: (VPSAccount) -> Void

    @AppStorage("preferredTerminal") private var preferredTerminal: String = TerminalAppType.terminal.rawValue
    @State private var accountToDelete: VPSAccount?

    private var selectionBinding: Binding<UUID?> {
        Binding(
            get: { accountStore.selectedAccountID },
            set: { newID in
                accountStore.selectedAccountID = newID
                onSelectAccount(accountStore.accounts.first(where: { $0.id == newID }))
            }
        )
    }

    private var deleteAlertBinding: Binding<Bool> {
        Binding(
            get: { accountToDelete != nil },
            set: { isPresented in
                if !isPresented {
                    accountToDelete = nil
                }
            }
        )
    }

    public init(
        accountStore: AccountStore,
        managers: [UUID: VPSManager],
        onSelectAccount: @escaping (VPSAccount?) -> Void,
        onEditAccount: @escaping (VPSAccount) -> Void,
        onDeleteAccount: @escaping (VPSAccount) -> Void
    ) {
        self.accountStore = accountStore
        self.managers = managers
        self.onSelectAccount = onSelectAccount
        self.onEditAccount = onEditAccount
        self.onDeleteAccount = onDeleteAccount
    }

    public var body: some View {
        List(selection: selectionBinding) {
            if !accountStore.accounts.isEmpty {
                Section("Servers") {
                    ForEach(accountStore.accounts) { account in
                        NavigationLink(value: account.id) {
                            SidebarServerRow(account: account, manager: managers[account.id])
                        }
                        .contextMenu {
                            serverContextMenu(for: account)
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .alert(
            "Delete Server?",
            isPresented: deleteAlertBinding,
            presenting: accountToDelete
        ) { account in
            Button("Delete", role: .destructive) {
                onDeleteAccount(account)
                accountToDelete = nil
            }
            Button("Cancel", role: .cancel) {
                accountToDelete = nil
            }
        } message: { account in
            Text("Remove \"\(account.name)\"? Its API key will be deleted from Keychain.")
        }
    }

    @ViewBuilder
    private func serverContextMenu(for account: VPSAccount) -> some View {
        let manager = managers[account.id]
        let hasIP = (manager?.ipAddress ?? "—") != "—"

        Button("Open SSH") {
            guard let manager, hasIP else { return }
            let terminal = TerminalAppType(rawValue: preferredTerminal) ?? .terminal
            TerminalLauncher.shared.launchSSH(
                host: manager.ipAddress,
                port: manager.sshPort,
                user: "root",
                terminal: terminal
            )
        }
        .disabled(!hasIP)

        Button("Copy IP Address") {
            guard let manager, hasIP else { return }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(manager.ipAddress, forType: .string)
        }
        .disabled(!hasIP)

        Button("Edit Server…") {
            onEditAccount(account)
        }

        Divider()

        Button("Delete Server…", role: .destructive) {
            accountToDelete = account
        }
    }
}

private struct SidebarServerRow: View {
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguage.system.rawValue
    let account: VPSAccount
    let manager: VPSManager?

    private var currentLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageRaw) ?? .system
    }

    private var indicatorColor: Color {
        guard let manager, manager.hasLoadedLiveInfo else {
            return Color.secondary.opacity(0.35)
        }
        if manager.serviceInfo?.suspended == true {
            return .orange
        }
        return manager.isRunning ? .green : .red
    }

    private var subtitleText: String {
        if let ip = manager?.ipAddress, ip != "—" {
            return ip
        }
        return currentLanguage.localizedFormat("VEID %@", account.veid)
    }

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(indicatorColor)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 2) {
                Text(account.name)
                    .font(.body.weight(.medium))
                    .lineLimit(1)

                Text(subtitleText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}
