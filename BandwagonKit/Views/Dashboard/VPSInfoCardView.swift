import AppKit
import SwiftUI
import BandwagonCore

public struct VPSInfoCardView: View {
    public let manager: VPSManager

    @State private var hasCopiedIP = false
    @State private var copyResetTask: Task<Void, Never>?

    public init(manager: VPSManager) {
        self.manager = manager
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Server Specifications")
                .font(.headline)
                .padding(.horizontal, 4)

            MetricTile(cornerRadius: 10) {
                VStack(spacing: 10) {
                    SpecRow("IP Address") {
                        HStack(spacing: 8) {
                            Text(manager.ipAddress)
                                .font(.body.monospaced())
                                .textSelection(.enabled)

                            if manager.ipAddress != "—" {
                                Button(action: copyIP) {
                                    Image(systemName: hasCopiedIP ? "checkmark.circle.fill" : "doc.on.doc")
                                        .foregroundStyle(hasCopiedIP ? Color.green : Color.secondary)
                                }
                                .buttonStyle(.plain)
                                .help(hasCopiedIP ? "Copied" : "Copy IP Address")
                            }
                        }
                    }

                    Divider()

                    SpecRow("Location") {
                        Text(manager.nodeLocation)
                            .textSelection(.enabled)
                    }

                    Divider()

                    SpecRow("Operating System") {
                        Text(manager.osName)
                            .textSelection(.enabled)
                    }

                    Divider()

                    SpecRow("Hostname") {
                        Text(manager.hostname)
                            .font(.body.monospaced())
                            .textSelection(.enabled)
                    }

                    Divider()

                    SpecRow("SSH Port") {
                        Text(String(manager.sshPort))
                            .font(.body.monospaced())
                            .textSelection(.enabled)
                    }

                    if let plan = manager.serviceInfo?.plan, !plan.isEmpty {
                        Divider()

                        SpecRow("Plan") {
                            Text(plan)
                                .font(.body.monospaced())
                                .textSelection(.enabled)
                        }
                    }
                }
            }
            .onChange(of: manager.id) { _, _ in
                copyResetTask?.cancel()
                hasCopiedIP = false
            }
        }
    }

    private func copyIP() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(manager.ipAddress, forType: .string)
        hasCopiedIP = true
        copyResetTask?.cancel()
        copyResetTask = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            hasCopiedIP = false
        }
    }
}

private struct SpecRow<Value: View>: View {
    let titleKey: LocalizedStringKey
    let value: Value

    init(_ titleKey: LocalizedStringKey, @ViewBuilder value: () -> Value) {
        self.titleKey = titleKey
        self.value = value()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(titleKey)
                .foregroundStyle(.secondary)

            Spacer(minLength: 16)

            value
                .multilineTextAlignment(.trailing)
        }
    }
}
