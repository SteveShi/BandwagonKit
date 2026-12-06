import Foundation
import Observation
import BandwagonAPI

/// VPS 操作类型（用于多语言结构化反馈）
public enum VPSActionKind: String, Sendable, Equatable {
    case start
    case stop
    case restart
    case forceStop
    case createSnapshot
    case deleteSnapshot
    case restoreSnapshot
    case migration
    case reinstallOS
    case resetRootPassword
    case setHostname
    case setPTR
    case addIPv6
    case deleteIPv6
}

/// 结构化操作或加载反馈
public struct VPSActionFeedback: Sendable, Equatable {
    public let action: VPSActionKind?
    public let isError: Bool
    public let detail: String?

    public init(action: VPSActionKind?, isError: Bool, detail: String? = nil) {
        self.action = action
        self.isError = isError
        self.detail = detail
    }
}

/// 管理单台 VPS 的实时状态与所有后端操作
@Observable
public final class VPSManager: @unchecked Sendable, Identifiable {
    public var id: UUID { account.id }
    public private(set) var account: VPSAccount
    public private(set) var client: BWGClient

    // 数据缓存
    public var serviceInfo: BWGServiceInfo?
    public var liveInfo: BWGLiveServiceInfo?
    public var snapshots: [BWGSnapshotItem] = []
    public var migrationLocations: BWGMigrationLocationsResponse?
    public var availableOS: BWGAvailableOS?
    public var auditLogs: [BWGAuditLogItem] = []
    public var diskIO: BWGDiskIO?
    public var rateLimitStatus: BWGRateLimitStatus?
    public var sshKeys: [BWGSshKeyItem] = []

    // 运行状态
    public var isLoading: Bool = false
    public var isRefreshing: Bool = false
    public var isPerformingAction: Bool = false
    public var actionFeedbackMessage: String?
    public var lastFeedback: VPSActionFeedback?
    public var lastUpdated: Date?
    public var errorMessage: String?

    public init(account: VPSAccount, apiKey: String) {
        self.account = account
        self.client = BWGClient(veid: account.veid, apiKey: apiKey)
    }

    /// 原位更新服务器名称、端口或 API Key，保留已加载的监控数据
    public func updateAccount(_ account: VPSAccount, apiKey: String? = nil) {
        self.account = account
        if let apiKey {
            let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedKey.isEmpty {
                self.client = BWGClient(veid: account.veid, apiKey: trimmedKey)
            }
        }
    }

    /// 清空操作提示与错误反馈
    public func clearFeedback() {
        errorMessage = nil
        actionFeedbackMessage = nil
        lastFeedback = nil
    }

    /// 判断错误是否源于异步任务取消（服务器切换时不弹出错误提示）
    public static func isCancellationError(_ error: Error) -> Bool {
        if error is CancellationError {
            return true
        }
        if let urlError = error as? URLError, urlError.code == .cancelled {
            return true
        }
        if let bwgError = error as? BWGError, bwgError == .networkError("cancelled") {
            return true
        }
        return false
    }

    // MARK: - Computed Properties

    public var hasLoadedLiveInfo: Bool {
        liveInfo != nil
    }

    public var isRunning: Bool {
        liveInfo?.isRunning ?? false
    }

    public var ipAddress: String {
        serviceInfo?.primaryIP ?? "—"
    }

    public var sshPort: Int {
        account.customSSHPort ?? liveInfo?.sshPort ?? serviceInfo?.sshPort ?? 22
    }

    public var nodeLocation: String {
        serviceInfo?.nodeLocation ?? "—"
    }

    public var osName: String {
        serviceInfo?.os ?? "—"
    }

    public var hostname: String {
        liveInfo?.liveHostname ?? serviceInfo?.hostname ?? "—"
    }

    public var cpuUsageDescription: String {
        guard let live = liveInfo else { return "—" }
        let averages = live.loadAverages
        if !averages.isEmpty {
            let parts = averages.prefix(3).map { String(format: "%.2f", $0) }
            return parts.joined(separator: " · ")
        } else if let load = live.load1Min {
            return String(format: "%.2f", load)
        }
        return "—"
    }

    public var cpuUsagePercentage: Double {
        guard let load = liveInfo?.load1Min else { return 0.0 }
        // 归一化 CPU 负载，以 2.0 作为 2 核基准归一化并限制在 0.0 ~ 1.0
        return min(max(load / 2.0, 0.0), 1.0)
    }

    public var isCpuThrottled: Bool {
        liveInfo?.isCpuThrottled == 1
    }

    public var memoryTotalBytes: Int64? {
        liveInfo?.memoryTotalBytes ?? serviceInfo?.planRam
    }

    public var memoryUsedBytes: Int64? {
        if let used = liveInfo?.memUsedBytes {
            return used
        }
        if let total = memoryTotalBytes, let avail = liveInfo?.memAvailableBytes {
            return max(0, total - avail)
        }
        return nil
    }

    public var memoryUsagePercentage: Double {
        if let used = memoryUsedBytes, let total = memoryTotalBytes, total > 0 {
            return min(max(Double(used) / Double(total), 0.0), 1.0)
        }
        return liveInfo?.memoryUsedPercentage ?? 0.0
    }

    public var memoryUsageDescription: String {
        guard let used = memoryUsedBytes, let total = memoryTotalBytes, total > 0 else { return "—" }
        let usedMB = Double(used) / (1024.0 * 1024.0)
        let totalMB = Double(total) / (1024.0 * 1024.0)
        let totalStr = Self.formatMetricTotal(totalMB, maxDecimals: 2)
        return String(format: "%.2f / %@ MB", usedMB, totalStr)
    }

    public var swapTotalBytes: Int64? {
        liveInfo?.swapTotalBytes ?? serviceInfo?.planSwap
    }

    public var swapUsedBytes: Int64? {
        liveInfo?.swapUsedBytes
    }

    public var swapUsagePercentage: Double {
        if let used = swapUsedBytes, let total = swapTotalBytes, total > 0 {
            return min(max(Double(used) / Double(total), 0.0), 1.0)
        }
        return 0.0
    }

    public var swapUsageDescription: String? {
        guard let used = swapUsedBytes, let total = swapTotalBytes, total > 0 else { return nil }
        let usedMB = Double(used) / (1024.0 * 1024.0)
        let totalMB = Double(total) / (1024.0 * 1024.0)
        let totalStr = Self.formatMetricTotal(totalMB, maxDecimals: 2)
        return String(format: "%.2f / %@ MB", usedMB, totalStr)
    }

    public var diskTotalBytes: Int64? {
        liveInfo?.diskTotalBytes ?? serviceInfo?.planDisk
    }

    public var diskUsedBytes: Int64? {
        liveInfo?.diskUsedBytes
    }

    public var diskUsagePercentage: Double {
        if let used = diskUsedBytes, let total = diskTotalBytes, total > 0 {
            return min(max(Double(used) / Double(total), 0.0), 1.0)
        }
        return liveInfo?.diskUsedPercentage ?? 0.0
    }

    public var diskUsageDescription: String {
        guard let used = diskUsedBytes, let total = diskTotalBytes, total > 0 else { return "—" }
        let usedGB = Double(used) / (1024.0 * 1024.0 * 1024.0)
        let totalGB = Double(total) / (1024.0 * 1024.0 * 1024.0)
        let totalStr = Self.formatMetricTotal(totalGB, maxDecimals: 1)
        return String(format: "%.1f / %@ GB", usedGB, totalStr)
    }

    public var bandwidthUsagePercentage: Double {
        serviceInfo?.bandwidthUsedPercentage ?? 0.0
    }

    public var bandwidthUsageDescription: String {
        guard let usedRaw = serviceInfo?.dataCounter, let totalRaw = serviceInfo?.planMonthlyData, totalRaw > 0 else { return "—" }
        let multiplier = serviceInfo?.monthlyDataMultiplier ?? 1.0
        let usedGB = (Double(usedRaw) * multiplier) / (1024.0 * 1024.0 * 1024.0)
        let totalGB = Double(totalRaw) / (1024.0 * 1024.0 * 1024.0)
        let totalStr = Self.formatMetricTotal(totalGB, maxDecimals: 2)
        return String(format: "%.2f / %@ GB", usedGB, totalStr)
    }

    public static func formatMetricTotal(_ value: Double, maxDecimals: Int = 2) -> String {
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f", value)
        }
        let formatter = NumberFormatter()
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = maxDecimals
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.\(maxDecimals)f", value)
    }

    // MARK: - Data Fetching

    @MainActor
    public func refreshAll() async {
        if serviceInfo == nil {
            isLoading = true
        } else {
            isRefreshing = true
        }
        errorMessage = nil
        if lastFeedback?.isError == true {
            lastFeedback = nil
        }

        do {
            async let serviceInfoTask = client.getServiceInfo()
            async let liveInfoTask = client.getLiveServiceInfo()

            let (service, live) = try await (serviceInfoTask, liveInfoTask)
            self.serviceInfo = service
            self.liveInfo = live
            self.lastUpdated = Date()
        } catch {
            if !Task.isCancelled && !Self.isCancellationError(error) {
                self.errorMessage = error.localizedDescription
                self.lastFeedback = VPSActionFeedback(action: nil, isError: true, detail: error.localizedDescription)
            }
        }

        isLoading = false
        isRefreshing = false
    }

    @MainActor
    public func refreshLiveInfo() async {
        do {
            let live = try await client.getLiveServiceInfo()
            self.liveInfo = live
            self.lastUpdated = Date()
        } catch {
            // 静默更新 live 状态时不重置已有数据
            print("Failed to refresh live info: \(error)")
        }
    }

    @MainActor
    public func loadSnapshots() async {
        do {
            let res = try await client.listSnapshots()
            self.snapshots = res.snapshots ?? []
        } catch {
            recordLoadError(error)
        }
    }

    @MainActor
    public func loadMigrationLocations() async {
        do {
            let res = try await client.getMigrationLocations()
            self.migrationLocations = res
        } catch let error as BWGError {
            if case .apiError(let code, let message) = error, code == 733102 {
                // 部分套餐不支持迁移，交由界面展示不可迁移空状态
                self.migrationLocations = BWGMigrationLocationsResponse(
                    error: code,
                    message: message,
                    currentLocation: nil,
                    locations: [],
                    descriptions: nil
                )
                return
            }
            recordLoadError(error)
        } catch {
            recordLoadError(error)
        }
    }

    @MainActor
    public func loadAvailableOS() async {
        do {
            let res = try await client.getAvailableOS()
            self.availableOS = res
        } catch {
            recordLoadError(error)
        }
    }

    @MainActor
    public func loadAuditLogs() async {
        do {
            let res = try await client.getAuditLog()
            self.auditLogs = res.log ?? []
        } catch {
            recordLoadError(error)
        }
    }

    @MainActor
    public func loadDiskIO() async {
        do {
            let res = try await client.getDiskIO()
            self.diskIO = res
        } catch {
            recordLoadError(error)
        }
    }

    @MainActor
    public func loadRateLimitStatus() async {
        do {
            let res = try await client.getRateLimitStatus()
            self.rateLimitStatus = res
        } catch {
            recordLoadError(error)
        }
    }

    @MainActor
    public func loadSshKeys() async {
        do {
            let res = try await client.getSshKeys()
            self.sshKeys = res.keys ?? []
        } catch {
            recordLoadError(error)
        }
    }

    @MainActor
    private func recordLoadError(_ error: Error) {
        guard !Task.isCancelled && !Self.isCancellationError(error) else { return }
        self.errorMessage = error.localizedDescription
        self.lastFeedback = VPSActionFeedback(action: nil, isError: true, detail: error.localizedDescription)
    }

    // MARK: - Actions

    @MainActor
    private func executeAction(
        kind: VPSActionKind,
        name: String,
        _ block: () async throws -> BWGAPIResponse
    ) async {
        isPerformingAction = true
        clearFeedback()

        do {
            let response = try await block()
            if response.isSuccess {
                actionFeedbackMessage = "\(name) executed successfully."
                lastFeedback = VPSActionFeedback(action: kind, isError: false, detail: nil)
                // 稍后刷新状态
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await refreshAll()
            } else {
                errorMessage = response.message ?? "Action failed."
                lastFeedback = VPSActionFeedback(action: kind, isError: true, detail: response.message)
            }
        } catch {
            errorMessage = error.localizedDescription
            lastFeedback = VPSActionFeedback(action: kind, isError: true, detail: error.localizedDescription)
        }

        isPerformingAction = false
    }

    @MainActor
    public func start() async {
        await executeAction(kind: .start, name: "Start") {
            try await client.start()
        }
    }

    @MainActor
    public func stop() async {
        await executeAction(kind: .stop, name: "Stop") {
            try await client.stop()
        }
    }

    @MainActor
    public func restart() async {
        await executeAction(kind: .restart, name: "Restart") {
            try await client.restart()
        }
    }

    @MainActor
    public func forceStop() async {
        await executeAction(kind: .forceStop, name: "Force Stop") {
            try await client.kill()
        }
    }

    @MainActor
    public func createSnapshot(description: String? = nil) async {
        await executeAction(kind: .createSnapshot, name: "Create Snapshot") {
            try await client.createSnapshot(description: description)
        }
        await loadSnapshots()
    }

    @MainActor
    public func deleteSnapshot(key: String) async {
        await executeAction(kind: .deleteSnapshot, name: "Delete Snapshot") {
            try await client.deleteSnapshot(key: key)
        }
        await loadSnapshots()
    }

    @MainActor
    public func restoreSnapshot(key: String) async {
        await executeAction(kind: .restoreSnapshot, name: "Restore Snapshot") {
            try await client.restoreSnapshot(key: key)
        }
    }

    @MainActor
    public func startMigration(to location: String) async {
        await executeAction(kind: .migration, name: "Migration") {
            try await client.startMigration(location: location)
        }
    }

    @MainActor
    public func reinstallOS(to template: String) async {
        await executeAction(kind: .reinstallOS, name: "Reinstall OS") {
            try await client.reinstallOS(os: template)
        }
    }

    @MainActor
    public func resetRootPassword() async {
        await executeAction(kind: .resetRootPassword, name: "Reset Root Password") {
            try await client.resetRootPassword()
        }
    }

    @MainActor
    public func setHostname(_ newHostname: String) async {
        await executeAction(kind: .setHostname, name: "Set Hostname") {
            try await client.setHostname(newHostname)
        }
    }

    @MainActor
    public func setPTR(ip: String, ptr: String) async {
        await executeAction(kind: .setPTR, name: "Set PTR") {
            try await client.setPTR(ip: ip, ptr: ptr)
        }
    }

    @MainActor
    public func addIPv6() async {
        await executeAction(kind: .addIPv6, name: "Add IPv6") {
            try await client.addIPv6()
        }
    }

    @MainActor
    public func deleteIPv6(ip: String) async {
        await executeAction(kind: .deleteIPv6, name: "Delete IPv6") {
            try await client.deleteIPv6(ip: ip)
        }
    }
}
