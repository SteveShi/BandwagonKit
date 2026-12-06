import AppKit
import SwiftUI
import BandwagonCore

public struct NetworkView: View {
    public let manager: VPSManager

    @State private var targetIPv6ToDelete: String?
    @State private var copiedIP: String?
    @State private var copyResetTask: Task<Void, Never>?

    private var deleteIPv6AlertBinding: Binding<Bool> {
        Binding(
            get: { targetIPv6ToDelete != nil },
            set: { if !$0 { targetIPv6ToDelete = nil } }
        )
    }

    private var isIPv6Disabled: Bool {
        manager.isPerformingAction || manager.serviceInfo?.locationIpv6Ready == false
    }

    public init(manager: VPSManager) {
        self.manager = manager
    }

    public var body: some View {
        Form {
            Section {
                if let ips = manager.serviceInfo?.ipAddresses, !ips.isEmpty {
                    ForEach(ips, id: \.self) { ip in
                        IPAddressRow(
                            ip: ip,
                            isCopied: copiedIP == ip,
                            isPerformingAction: manager.isPerformingAction,
                            onCopy: { copyIP(ip) },
                            onDeleteIPv6: { targetIPv6ToDelete = ip }
                        )
                    }
                } else {
                    ContentUnavailableView {
                        Label("No IP Addresses", systemImage: "network")
                    } description: {
                        Text("Refresh server details to view allocated IP addresses.")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
            } header: {
                HStack {
                    Text("Allocated IP Addresses")
                    Spacer()
                    Button {
                        Task { await manager.addIPv6() }
                    } label: {
                        Label("Allocate IPv6 Address", systemImage: "plus")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(isIPv6Disabled)
                }
            } footer: {
                Text("IPv6 allocation depends on data center support.")
            }
        }
        .formStyle(.grouped)
        .task(id: manager.id) {
            copyResetTask?.cancel()
            targetIPv6ToDelete = nil
            copiedIP = nil
        }
        .alert(
            "Release IPv6 Address?",
            isPresented: deleteIPv6AlertBinding,
            presenting: targetIPv6ToDelete
        ) { ip in
            Button("Release", role: .destructive) {
                Task { await manager.deleteIPv6(ip: ip) }
                targetIPv6ToDelete = nil
            }
            Button("Cancel", role: .cancel) {
                targetIPv6ToDelete = nil
            }
        } message: { ip in
            Text("Release IPv6 address \(ip) from this VPS?")
        }
    }

    private func copyIP(_ ip: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ip, forType: .string)
        copiedIP = ip
        copyResetTask?.cancel()
        copyResetTask = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            copiedIP = nil
        }
    }
}

private struct IPAddressRow: View {
    let ip: String
    let isCopied: Bool
    let isPerformingAction: Bool
    let onCopy: () -> Void
    let onDeleteIPv6: () -> Void

    private var isIPv6: Bool {
        ip.contains(":")
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(isIPv6 ? "IPv6" : "IPv4")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 4, style: .continuous))

            Text(ip)
                .font(.body.monospaced())
                .textSelection(.enabled)

            Spacer()

            Button(action: onCopy) {
                Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
                    .foregroundStyle(isCopied ? Color.green : Color.secondary)
            }
            .buttonStyle(.plain)
            .help(isCopied ? "Copied" : "Copy IP Address")

            if isIPv6 {
                Button(role: .destructive, action: onDeleteIPv6) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red)
                .disabled(isPerformingAction)
                .help("Release IPv6")
            }
        }
    }
}
