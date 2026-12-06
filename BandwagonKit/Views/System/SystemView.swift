import SwiftUI
import BandwagonCore

public struct SystemView: View {
    public let manager: VPSManager

    @State private var newHostname = ""
    @State private var newPTR = ""
    @State private var selectedOS = ""
    @State private var isLoadingTemplates = false
    @State private var showReinstallAlert = false
    @State private var showPasswordResetAlert = false

    private var trimmedHostname: String {
        newHostname.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedPTR: String {
        newPTR.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public init(manager: VPSManager) {
        self.manager = manager
    }

    public var body: some View {
        Form {
            Section("Identity") {
                LabeledContent("Hostname") {
                    HStack(spacing: 8) {
                        TextField("", text: $newHostname, prompt: Text(manager.hostname))
                            .labelsHidden()

                        Button("Save") {
                            Task { await manager.setHostname(trimmedHostname) }
                        }
                        .disabled(trimmedHostname.isEmpty || manager.isPerformingAction)
                    }
                }

                LabeledContent("PTR Record") {
                    HStack(spacing: 8) {
                        TextField("", text: $newPTR, prompt: Text("ptr.yourdomain.com"))
                            .labelsHidden()

                        Button("Save") {
                            guard let ip = manager.serviceInfo?.primaryIP else { return }
                            Task { await manager.setPTR(ip: ip, ptr: trimmedPTR) }
                        }
                        .disabled(trimmedPTR.isEmpty || manager.serviceInfo?.primaryIP == nil || manager.isPerformingAction)
                    }
                }
            }

            Section {
                if let templates = manager.availableOS?.templates, !templates.isEmpty {
                    Picker("OS Template", selection: $selectedOS) {
                        ForEach(templates, id: \.self) { template in
                            Text(template).tag(template)
                        }
                    }

                    HStack {
                        Spacer()
                        Button("Reinstall OS…", role: .destructive) {
                            showReinstallAlert = true
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)
                        .disabled(selectedOS.isEmpty || manager.isPerformingAction)
                    }
                } else if isLoadingTemplates {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Loading OS templates…")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("No OS templates available.")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Operating System")
            } footer: {
                Text("Reinstalling the operating system erases all current data on the disk.")
            }

            Section("Credentials") {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Root Password")
                        Text("Generate a new root password and reboot the VPS.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button("Reset Password…", role: .destructive) {
                        showPasswordResetAlert = true
                    }
                    .disabled(manager.isPerformingAction)
                }
            }
        }
        .formStyle(.grouped)
        .task(id: manager.id) {
            newHostname = ""
            newPTR = ""
            selectedOS = ""
            isLoadingTemplates = true
            await manager.loadAvailableOS()
            if let installed = manager.availableOS?.installed,
               manager.availableOS?.templates?.contains(installed) == true {
                selectedOS = installed
            } else if let first = manager.availableOS?.templates?.first {
                selectedOS = first
            }
            isLoadingTemplates = false
        }
        .alert("Reinstall Operating System?", isPresented: $showReinstallAlert) {
            Button("Reinstall OS", role: .destructive) {
                Task { await manager.reinstallOS(to: selectedOS) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Reinstalling \"\(selectedOS)\" will erase all current data on the disk. Proceed?")
        }
        .alert("Reset Root Password?", isPresented: $showPasswordResetAlert) {
            Button("Reset Password", role: .destructive) {
                Task { await manager.resetRootPassword() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will generate a new root password and restart the VPS.")
        }
    }
}
