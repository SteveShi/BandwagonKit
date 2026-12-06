import Testing
import Foundation
@testable import BandwagonCore
import BandwagonAPI

@Suite("BandwagonCore Tests")
struct BandwagonCoreTests {

    @Test("AccountStore add, update and delete flow")
    func testAccountStoreCRUD() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let storageURL = tempDir.appendingPathComponent("test_accounts.json")

        let store = AccountStore(storageURL: storageURL)
        #expect(store.accounts.isEmpty)

        // Add account
        let account = try store.addAccount(
            name: "HK Node",
            veid: "123456",
            apiKey: "private_key_abc",
            colorHex: "#00FF00",
            customSSHPort: 2222
        )
        #expect(store.accounts.count == 1)
        #expect(store.selectedAccount?.name == "HK Node")
        #expect(store.selectedAccount?.veid == "123456")
        #expect(store.selectedAccount?.customSSHPort == 2222)

        // Delete account
        store.deleteAccount(id: account.id)
        #expect(store.accounts.isEmpty)

        // Clean up
        try? FileManager.default.removeItem(at: tempDir)
    }

    @Test("VPSManager initialization and computed properties")
    func testVPSManagerInit() {
        let account = VPSAccount(name: "US West", veid: "9999", customSSHPort: 29812)
        let manager = VPSManager(account: account, apiKey: "dummy_key")

        #expect(manager.account.name == "US West")
        #expect(manager.sshPort == 29812)
        #expect(manager.isRunning == false)
        #expect(manager.ipAddress == "—")
    }

    @Test("VPSManager resource metrics computation with live and service info")
    func testVPSManagerResourceMetrics() {
        let account = VPSAccount(name: "Test Node", veid: "2006064")
        let manager = VPSManager(account: account, apiKey: "dummy_key")

        let live = BWGLiveServiceInfo(
            error: 0,
            vmType: "kvm",
            veStatus: "Running",
            loadAverage: "0.10 0.05 0.01 1/150 12345",
            liveHostname: "valued-hops-6.localdomain",
            sshPort: 29812,
            memAvailableKB: 786432,
            planRam: 1073741824,
            veUsedDiskSpaceBytes: 5368709120,
            veDiskQuotaGB: 20
        )
        let service = BWGServiceInfo(
            error: 0,
            vmType: "kvm",
            hostname: "fallback.localdomain",
            nodeLocation: "US, California",
            planMonthlyData: 2147483648000,
            planDisk: 21474836480,
            planRam: 1073741824,
            dataCounter: 1045860000000,
            sshPort: 22
        )

        manager.liveInfo = live
        manager.serviceInfo = service

        #expect(manager.isRunning == true)
        #expect(manager.hostname == "valued-hops-6.localdomain")
        #expect(manager.sshPort == 29812)
        #expect(manager.cpuUsageDescription == "0.10 · 0.05 · 0.01")
        #expect(manager.cpuUsagePercentage == 0.05)
        #expect(manager.memoryTotalBytes == 1073741824)
        #expect(manager.memoryUsagePercentage == 0.25)
        #expect(manager.diskTotalBytes == 21474836480)
        #expect(manager.diskUsedBytes == 5368709120)
        #expect(manager.diskUsagePercentage == 0.25)
        #expect(manager.memoryUsageDescription == "256.00 / 1024 MB")
        #expect(manager.diskUsageDescription == "5.0 / 20 GB")
        #expect(manager.bandwidthUsageDescription == "974.03 / 2000 GB")
        #expect(manager.bandwidthUsagePercentage > 0.48 && manager.bandwidthUsagePercentage < 0.49)
    }

    @Test("VPSManager updateAccount preserves cached metrics and updates properties")
    func testVPSManagerUpdateAccountPreservesMetrics() {
        let initial = VPSAccount(name: "Old Name", veid: "1001", customSSHPort: 22)
        let manager = VPSManager(account: initial, apiKey: "key_old")
        manager.liveInfo = BWGLiveServiceInfo(error: 0, vmType: "kvm", veStatus: "Running")
        manager.serviceInfo = BWGServiceInfo(error: 0, hostname: "host.example", nodeLocation: "US, LA", ipAddresses: ["1.2.3.4"])

        var updated = initial
        updated.name = "New Name"
        updated.customSSHPort = 28822
        manager.updateAccount(updated, apiKey: "key_new")

        #expect(manager.account.name == "New Name")
        #expect(manager.sshPort == 28822)
        #expect(manager.hasLoadedLiveInfo == true)
        #expect(manager.isRunning == true)
        #expect(manager.ipAddress == "1.2.3.4")
    }

    @Test("VPSManager clearFeedback resets structured feedback and legacy messages")
    func testVPSManagerClearFeedback() {
        let account = VPSAccount(name: "Node", veid: "1002")
        let manager = VPSManager(account: account, apiKey: "key")
        manager.errorMessage = "Some error"
        manager.actionFeedbackMessage = "Some message"
        manager.lastFeedback = VPSActionFeedback(action: .restart, isError: false, detail: nil)

        manager.clearFeedback()

        #expect(manager.errorMessage == nil)
        #expect(manager.actionFeedbackMessage == nil)
        #expect(manager.lastFeedback == nil)
    }

    @Test("CustomTerminalCommandBuilder returns nil for blank template")
    func testCustomTerminalBlankTemplate() {
        #expect(CustomTerminalCommandBuilder.buildCommand(template: "   \n ", host: "1.2.3.4", port: 22, user: "root") == nil)
    }

    @Test("CustomTerminalCommandBuilder quotes shell metacharacters")
    func testCustomTerminalShellQuoting() {
        let cmd = CustomTerminalCommandBuilder.buildCommand(
            template: "wezterm start -- ssh -p {port} {user}@{host}",
            host: "1.2.3.4;rm -rf /",
            port: 29812,
            user: "o'malley"
        )
        #expect(cmd == "wezterm start -- ssh -p '29812' 'o'\\''malley'@'1.2.3.4;rm -rf /'")
    }

    @Test("CustomTerminalCommandBuilder generates suggested template from app URL")
    func testCustomTerminalSuggestedTemplate() {
        let url = URL(fileURLWithPath: "/Applications/Alacritty.app")
        #expect(CustomTerminalCommandBuilder.suggestedTemplate(forApplicationURL: url) == "open -a \"Alacritty\" --args ssh -p {port} {user}@{host}")
    }

    @Test("CustomTerminalCommandBuilder performs single-pass token replacement")
    func testCustomTerminalSinglePassReplacement() {
        let cmd = CustomTerminalCommandBuilder.buildCommand(
            template: "ssh -p {port} {user}@{host}",
            host: "{user}.example.com",
            port: 22,
            user: "alice"
        )
        #expect(cmd == "ssh -p '22' 'alice'@'{user}.example.com'")
    }

    @Test("CustomTerminalCommandBuilder escapes shell expansion characters in app name")
    func testCustomTerminalEscapesAppName() {
        let url = URL(fileURLWithPath: "/Applications/Term`$(id)`.app")
        #expect(CustomTerminalCommandBuilder.suggestedTemplate(forApplicationURL: url) == "open -a \"Term\\`\\$(id)\\`\" --args ssh -p {port} {user}@{host}")
    }

    @Test("VPSManager ignores CancellationError during refresh")
    func testVPSManagerIgnoresCancellation() {
        let account = VPSAccount(name: "Node", veid: "1003")
        let manager = VPSManager(account: account, apiKey: "key")
        #expect(VPSManager.isCancellationError(CancellationError()) == true)
        #expect(VPSManager.isCancellationError(URLError(.cancelled)) == true)
        #expect(VPSManager.isCancellationError(BWGError.networkError("cancelled")) == true)
        #expect(VPSManager.isCancellationError(BWGError.invalidCredentials) == false)
        _ = manager
    }
}
