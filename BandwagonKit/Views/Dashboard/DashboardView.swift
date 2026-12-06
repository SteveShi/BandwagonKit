import SwiftUI
import BandwagonCore

public struct DashboardView: View {
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguage.system.rawValue

    public let manager: VPSManager

    private var currentLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageRaw) ?? .system
    }

    private let gridColumns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    private var cpuDetailText: String {
        guard manager.liveInfo != nil else { return "—" }
        if manager.isCpuThrottled {
            return currentLanguage.localizedFormat("Throttled · Load: %@", manager.cpuUsageDescription)
        }
        if (manager.liveInfo?.load1Min ?? 0) == 0 {
            return currentLanguage.localizedFormat("Load: %@ (Idle)", manager.cpuUsageDescription)
        }
        return currentLanguage.localizedFormat("Load: %@", manager.cpuUsageDescription)
    }

    private var ramSubDetailText: String? {
        guard let swap = manager.swapUsageDescription else { return nil }
        return currentLanguage.localizedFormat("Swap: %@", swap)
    }

    private var bandwidthSubDetailText: String? {
        guard let date = manager.serviceInfo?.dataResetDate else { return nil }
        return currentLanguage.localizedFormat("Resets %@", date.formatted(date: .numeric, time: .omitted))
    }

    public init(manager: VPSManager) {
        self.manager = manager
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                OverviewStatusBar(manager: manager)

                LazyVGrid(columns: gridColumns, spacing: 14) {
                    ResourceGaugeCardView(
                        titleKey: "CPU Load",
                        icon: "cpu",
                        percentage: manager.cpuUsagePercentage,
                        detailText: cpuDetailText,
                        accentColor: .accentColor
                    )

                    ResourceGaugeCardView(
                        titleKey: "Memory",
                        icon: "memorychip",
                        percentage: manager.memoryUsagePercentage,
                        detailText: manager.memoryUsageDescription,
                        subDetailText: ramSubDetailText,
                        accentColor: .accentColor
                    )

                    ResourceGaugeCardView(
                        titleKey: "Disk",
                        icon: "internaldrive",
                        percentage: manager.diskUsagePercentage,
                        detailText: manager.diskUsageDescription,
                        accentColor: .accentColor
                    )

                    ResourceGaugeCardView(
                        titleKey: "Bandwidth",
                        icon: "arrow.up.arrow.down.circle",
                        percentage: manager.bandwidthUsagePercentage,
                        detailText: manager.bandwidthUsageDescription,
                        subDetailText: bandwidthSubDetailText,
                        accentColor: .accentColor
                    )
                }

                VPSInfoCardView(manager: manager)
            }
            .padding(20)
        }
    }
}

private struct OverviewStatusBar: View {
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguage.system.rawValue
    let manager: VPSManager

    private var currentLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageRaw) ?? .system
    }

    var body: some View {
        HStack(spacing: 10) {
            StatusBadge(
                isRunning: manager.isRunning,
                isSuspended: manager.serviceInfo?.suspended ?? false
            )

            if let vmType = manager.serviceInfo?.vmType, !vmType.isEmpty {
                Text(vmType.uppercased())
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.secondary.opacity(0.1), in: Capsule())
            }

            if let lastUpdated = manager.lastUpdated {
                Text(currentLanguage.localizedFormat("Updated %@", lastUpdated.formatted(date: .omitted, time: .standard)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Spacer()

            if manager.isPerformingAction {
                ProgressView()
                    .controlSize(.small)
            }

            HStack(spacing: 6) {
                Button("Start") {
                    Task { await manager.start() }
                }
                .disabled(manager.isRunning || manager.isPerformingAction)

                Button("Restart") {
                    Task { await manager.restart() }
                }
                .disabled(!manager.isRunning || manager.isPerformingAction)

                Button("Stop") {
                    Task { await manager.stop() }
                }
                .disabled(!manager.isRunning || manager.isPerformingAction)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }
}
