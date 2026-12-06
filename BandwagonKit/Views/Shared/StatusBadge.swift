import SwiftUI

/// 服务器运行状态胶囊标识
public struct StatusBadge: View {
    public let isRunning: Bool
    public let isSuspended: Bool

    private var statusColor: Color {
        if isSuspended { return .orange }
        return isRunning ? .green : .red
    }

    private var statusTextKey: LocalizedStringKey {
        if isSuspended { return "Suspended" }
        return isRunning ? "Running" : "Stopped"
    }

    public init(isRunning: Bool, isSuspended: Bool = false) {
        self.isRunning = isRunning
        self.isSuspended = isSuspended
    }

    public var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(statusColor)
                .frame(width: 7, height: 7)

            Text(statusTextKey)
                .font(.caption.weight(.medium))
                .foregroundStyle(statusColor)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(statusColor.opacity(0.12), in: Capsule())
    }
}
