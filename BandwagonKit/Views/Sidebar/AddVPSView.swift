import SwiftUI
import BandwagonAPI
import BandwagonCore

public struct AddVPSView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguage.system.rawValue

    private var currentLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageRaw) ?? .system
    }

    public let accountStore: AccountStore
    public let onAdded: ((VPSAccount) -> Void)?

    @State private var veid: String = ""
    @State private var apiKey: String = ""
    @State private var serverName: String = ""
    @State private var sshPort: String = ""
    @State private var isVerifying: Bool = false
    @State private var errorMessage: String?
    @State private var verificationTask: Task<Void, Never>?

    private var canSubmit: Bool {
        !veid.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !isVerifying
    }

    public init(accountStore: AccountStore, onAdded: ((VPSAccount) -> Void)? = nil) {
        self.accountStore = accountStore
        self.onAdded = onAdded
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
                Section("Connection") {
                    TextField("VEID", text: $veid, prompt: Text("e.g. 123456"))
                    SecureField("API Key", text: $apiKey, prompt: Text("private_…"))
                }

                Section("Optional") {
                    TextField("Server Name", text: $serverName, prompt: Text("Defaults to hostname"))
                    TextField("SSH Port", text: $sshPort, prompt: Text("Defaults to server SSH port"))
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

                Button("Verify & Add", action: verifyAndAdd)
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSubmit)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .frame(width: 440, height: errorMessage == nil ? 315 : 370)
        .onDisappear {
            verificationTask?.cancel()
        }
    }

    private func verifyAndAdd() {
        let trimmedVeid = veid.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedName = serverName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPort = sshPort.trimmingCharacters(in: .whitespacesAndNewlines)

        var parsedPort: Int?
        if !trimmedPort.isEmpty {
            guard let port = Int(trimmedPort), (1...65535).contains(port) else {
                errorMessage = currentLanguage.localized("Enter a valid SSH port between 1 and 65535.")
                return
            }
            parsedPort = port
        }

        isVerifying = true
        errorMessage = nil

        verificationTask?.cancel()
        verificationTask = Task {
            let client = BWGClient(veid: trimmedVeid, apiKey: trimmedKey)
            do {
                let info = try await client.getServiceInfo()
                guard !Task.isCancelled else { return }

                let finalName = trimmedName.isEmpty
                    ? (info.hostname ?? "VPS \(trimmedVeid)")
                    : trimmedName

                let added = try accountStore.addAccount(
                    name: finalName,
                    veid: trimmedVeid,
                    apiKey: trimmedKey,
                    customSSHPort: parsedPort ?? info.sshPort
                )

                isVerifying = false
                onAdded?(added)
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
