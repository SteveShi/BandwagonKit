import SwiftUI
import BandwagonAPI
import BandwagonCore

/// 将结构化反馈与 API 错误转换为本地化展示文本
public enum VPSFeedbackPresenter {
    public static func message(for manager: VPSManager, language: AppLanguage = .current) -> (text: String, isError: Bool)? {
        if let feedback = manager.lastFeedback {
            if feedback.isError {
                if let detail = feedback.detail, !detail.isEmpty {
                    return (localizedDetail(detail, language: language), true)
                }
                if let action = feedback.action {
                    return (failureText(for: action, language: language), true)
                }
                return (language.localized("Action failed."), true)
            }
            if let action = feedback.action {
                return (successText(for: action, language: language), false)
            }
        }

        if let error = manager.errorMessage, !error.isEmpty {
            return (localizedDetail(error, language: language), true)
        }
        if let message = manager.actionFeedbackMessage, !message.isEmpty {
            return (message, false)
        }
        return nil
    }

    public static func localizedError(_ error: Error, language: AppLanguage = .current) -> String {
        guard let bwgError = error as? BWGError else {
            return error.localizedDescription
        }
        switch bwgError {
        case .invalidURL:
            return language.localized("Invalid API URL.")
        case .networkError(let details):
            return language.localizedFormat("Network error: %@", details)
        case .apiError(let code, let message):
            return language.localizedFormat("API error (%lld): %@", Int64(code), message)
        case .decodingError(let details):
            return language.localizedFormat("Failed to parse response: %@", details)
        case .invalidCredentials:
            return language.localized("Invalid VEID or API Key.")
        case .rateLimited(let reset):
            if let reset {
                return language.localizedFormat("API rate limit reached. Resets at %@.", reset.formatted())
            }
            return language.localized("API rate limit reached. Please try again later.")
        case .unknown:
            return language.localized("An unknown error occurred.")
        }
    }

    private static func localizedDetail(_ detail: String, language: AppLanguage) -> String {
        switch detail {
        case "Invalid API URL.":
            return language.localized("Invalid API URL.")
        case "Invalid VEID or API Key.":
            return language.localized("Invalid VEID or API Key.")
        case "API rate limit reached. Please try again later.":
            return language.localized("API rate limit reached. Please try again later.")
        case "An unknown error occurred.":
            return language.localized("An unknown error occurred.")
        default:
            if detail.hasPrefix("Network error: ") {
                let suffix = String(detail.dropFirst("Network error: ".count))
                return language.localizedFormat("Network error: %@", suffix)
            }
            if detail.hasPrefix("Failed to parse response: ") {
                let suffix = String(detail.dropFirst("Failed to parse response: ".count))
                return language.localizedFormat("Failed to parse response: %@", suffix)
            }
            if detail.hasPrefix("API rate limit reached. Resets at "),
               detail.hasSuffix(".") {
                let start = detail.index(detail.startIndex, offsetBy: "API rate limit reached. Resets at ".count)
                let end = detail.index(before: detail.endIndex)
                let timestamp = String(detail[start..<end])
                return language.localizedFormat("API rate limit reached. Resets at %@.", timestamp)
            }
            if detail.hasPrefix("API error ("),
               let closeParen = detail.range(of: "): ") {
                let codeStart = detail.index(detail.startIndex, offsetBy: "API error (".count)
                if let code = Int64(detail[codeStart..<closeParen.lowerBound]) {
                    let message = String(detail[closeParen.upperBound...])
                    return language.localizedFormat("API error (%lld): %@", code, message)
                }
            }
            return detail
        }
    }

    private static func successText(for action: VPSActionKind, language: AppLanguage) -> String {
        switch action {
        case .start:
            return language.localized("Server started.")
        case .stop:
            return language.localized("Server stopped.")
        case .restart:
            return language.localized("Server restarted.")
        case .forceStop:
            return language.localized("Server force stopped.")
        case .createSnapshot:
            return language.localized("Snapshot created.")
        case .deleteSnapshot:
            return language.localized("Snapshot deleted.")
        case .restoreSnapshot:
            return language.localized("Snapshot restoration started.")
        case .migration:
            return language.localized("Migration started.")
        case .reinstallOS:
            return language.localized("OS reinstallation started.")
        case .resetRootPassword:
            return language.localized("Root password reset.")
        case .setHostname:
            return language.localized("Hostname updated.")
        case .setPTR:
            return language.localized("PTR record updated.")
        case .addIPv6:
            return language.localized("IPv6 address allocated.")
        case .deleteIPv6:
            return language.localized("IPv6 address released.")
        }
    }

    private static func failureText(for action: VPSActionKind, language: AppLanguage) -> String {
        switch action {
        case .start:
            return language.localized("Failed to start server.")
        case .stop:
            return language.localized("Failed to stop server.")
        case .restart:
            return language.localized("Failed to restart server.")
        case .forceStop:
            return language.localized("Failed to force stop server.")
        case .createSnapshot:
            return language.localized("Failed to create snapshot.")
        case .deleteSnapshot:
            return language.localized("Failed to delete snapshot.")
        case .restoreSnapshot:
            return language.localized("Failed to restore snapshot.")
        case .migration:
            return language.localized("Failed to start migration.")
        case .reinstallOS:
            return language.localized("Failed to reinstall OS.")
        case .resetRootPassword:
            return language.localized("Failed to reset root password.")
        case .setHostname:
            return language.localized("Failed to update hostname.")
        case .setPTR:
            return language.localized("Failed to update PTR record.")
        case .addIPv6:
            return language.localized("Failed to allocate IPv6 address.")
        case .deleteIPv6:
            return language.localized("Failed to release IPv6 address.")
        }
    }
}

/// 可关闭的顶部操作反馈与错误提示条
public struct FeedbackBanner: View {
    public let message: String
    public let isError: Bool
    public let onDismiss: () -> Void

    public init(message: String, isError: Bool, onDismiss: @escaping () -> Void) {
        self.message = message
        self.isError = isError
        self.onDismiss = onDismiss
    }

    public var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? Color.red : Color.green)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .textSelection(.enabled)

            Spacer(minLength: 8)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Dismiss")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill((isError ? Color.red : Color.green).opacity(0.1))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder((isError ? Color.red : Color.green).opacity(0.25), lineWidth: 0.5)
                }
        }
    }
}
