import AppKit
import SwiftUI
import BandwagonAPI
import BandwagonCore

public struct SecurityView: View {
    public let manager: VPSManager

    @State private var isLoadingSecurity = false
    @State private var copiedKeyID: String?
    @State private var copyResetTask: Task<Void, Never>?

    public init(manager: VPSManager) {
        self.manager = manager
    }

    public var body: some View {
        Form {
            Section("API Rate Limits") {
                if let rate = manager.rateLimitStatus {
                    LabeledContent("Remaining (15 min)") {
                        Text(verbatim: "\(rate.remainingPoints15Min ?? 0)")
                            .font(.body.monospacedDigit())
                    }

                    LabeledContent("Remaining (24 hours)") {
                        Text(verbatim: "\(rate.remainingPoints24H ?? 0)")
                            .font(.body.monospacedDigit())
                    }
                } else if isLoadingSecurity {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Loading rate limits…")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Rate limit information unavailable.")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Registered SSH Keys") {
                if manager.sshKeys.isEmpty {
                    Text("No SSH keys registered.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(manager.sshKeys) { key in
                        SSHKeyRow(
                            item: key,
                            isCopied: copiedKeyID == key.id,
                            onCopy: { copyKey(key) }
                        )
                    }
                }
            }

            Section("Audit Log") {
                if manager.auditLogs.isEmpty {
                    Text("No recent audit log entries.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(manager.auditLogs) { log in
                        AuditLogRow(entry: log)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .task(id: manager.id) {
            copyResetTask?.cancel()
            copiedKeyID = nil
            isLoadingSecurity = true
            async let rateTask: () = manager.loadRateLimitStatus()
            async let keysTask: () = manager.loadSshKeys()
            async let logsTask: () = manager.loadAuditLogs()
            _ = await (rateTask, keysTask, logsTask)
            isLoadingSecurity = false
        }
    }

    private func copyKey(_ key: BWGSshKeyItem) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(key.key, forType: .string)
        copiedKeyID = key.id
        copyResetTask?.cancel()
        copyResetTask = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            copiedKeyID = nil
        }
    }
}

private struct SSHKeyRow: View {
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguage.system.rawValue
    let item: BWGSshKeyItem
    let isCopied: Bool
    let onCopy: () -> Void

    private var currentLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageRaw) ?? .system
    }

    var body: some View {
        HStack(spacing: 12) {
            Label {
                Text(item.name ?? currentLanguage.localized("Public Key"))
            } icon: {
                Image(systemName: "key")
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(item.key.count > 28 ? String(item.key.prefix(28)) + "…" : item.key)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .textSelection(.enabled)

            Button(action: onCopy) {
                Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
                    .foregroundStyle(isCopied ? Color.green : Color.secondary)
            }
            .buttonStyle(.plain)
            .help(isCopied ? "Copied" : "Copy SSH Key")
        }
    }
}

private struct AuditLogRow: View {
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguage.system.rawValue
    let entry: BWGAuditLogItem

    private var currentLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageRaw) ?? .system
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.type ?? currentLanguage.localized("Action"))
                    .font(.body.weight(.medium))

                if let details = entry.details, !details.isEmpty {
                    Text(details)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(entry.ip ?? "—")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)

                Text(entry.date.formatted(date: .numeric, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
            }
        }
    }
}
