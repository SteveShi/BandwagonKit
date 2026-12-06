import SwiftUI
import BandwagonAPI
import BandwagonCore

public struct EditVPSView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguage.system.rawValue

    private var currentLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageRaw) ?? .system
    }

    public let account: VPSAccount
    public let accountStore: AccountStore
    public let manager: VPSManager?
    public let onSaved: ((VPSAccount) -> Void)?

    @State private var serverName: String
    @State private var sshPort: String
    @State private var newAPIKey: String = ""
    @State private var isVerifying: Bool = false
    @State private var errorMessage: String?
    @State private var verificationTask: Task<Void, Never>?

    private var canSave: Bool {
        !serverName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isVerifying
    }

    public init(
        account: VPSAccount,
        accountStore: AccountStore,
        manager: VPSManager?,
        onSaved: ((VPSAccount) -> Void)? = nil
    ) {
        self.account = account
        self.accountStore = accountStore
        self.manager = manager
        self.onSaved = onSaved
        self._serverName = State(initialValue: account.name)
        self._sshPort = State(initialValue: account.customSSHPort.map(String.init) ?? "")
    }

    public var body: some View {
        VStack(spacing: 0) {
            if let error = errorMessage {
                FeedbackBanner(message: error, isError: true) {
                    errorMessage = nil
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
            }

            Form {
                Section("Server") {
                    TextField("Server Name", text: $serverName)

                    LabeledContent("VEID") {
                        Text(account.veid)
                            .font(.body.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }

                    TextField("SSH Port", text: $sshPort, prompt: Text("Default"))
                }

                Section {
                    SecureField("New API Key", text: $newAPIKey, prompt: Text("Leave blank to keep existing"))
                } header: {
                    Text("Credentials")
                } footer: {
                    Text("If entered, the new key is verified with KiwiVM before saving.")
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack(spacing: 12) {
                Button("Cancel") {
                    verificationTask?.cancel()
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                if isVerifying {
                    ProgressView()
                        .controlSize(.small)
                }

                Button("Save", action: saveChanges)
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSave)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .frame(width: 440, height: errorMessage == nil ? 335 : 390)
        .onDisappear {
            verificationTask?.cancel()
        }
    }

    private func saveChanges() {
        let trimmedName = serverName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPort = sshPort.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = newAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty else { return }

        var parsedPort: Int?
        if !trimmedPort.isEmpty {
            guard let port = Int(trimmedPort), (1...65535).contains(port) else {
                errorMessage = currentLanguage.localized("Enter a valid SSH port between 1 and 65535.")
                return
            }
            parsedPort = port
        }

        var updated = account
        updated.name = trimmedName
        updated.customSSHPort = parsedPort

        if trimmedKey.isEmpty {
            do {
                try accountStore.updateAccount(updated, newApiKey: nil)
                manager?.updateAccount(updated, apiKey: nil)
                onSaved?(updated)
                dismiss()
            } catch {
                errorMessage = VPSFeedbackPresenter.localizedError(error, language: currentLanguage)
            }
            return
        }

        isVerifying = true
        errorMessage = nil

        verificationTask?.cancel()
        verificationTask = Task {
            let client = BWGClient(veid: account.veid, apiKey: trimmedKey)
            do {
                _ = try await client.getServiceInfo()
                guard !Task.isCancelled else { return }

                try accountStore.updateAccount(updated, newApiKey: trimmedKey)
                manager?.updateAccount(updated, apiKey: trimmedKey)
                isVerifying = false
                onSaved?(updated)
                dismiss()
            } catch {
                guard !Task.isCancelled && !VPSManager.isCancellationError(error) else {
                    isVerifying = false
                    return
                }
                isVerifying = false
                errorMessage = VPSFeedbackPresenter.localizedError(error, language: currentLanguage)
            }
        }
    }
}
