# BandwagonKit macOS HIG UI Refactor Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Refactor BandwagonKit's macOS SwiftUI interface to conform to Apple macOS HIG (Sequoia + Tahoe Liquid Glass), including native two-column navigation with a unified toolbar segmented picker, clean native grouped forms and tables, functional Custom Terminal support, reliable server-switch reloads, and full English + Simplified Chinese localization.

**Architecture:** The app uses a single-window `Window` scene hosting a two-column `NavigationSplitView` backed by a root-cached `[UUID: VPSManager]` dictionary. System Liquid Glass remains confined to the sidebar and unified toolbar (`.principal` 6-segment picker + icon-only trailing controls), while detail views retire `GlassCard` in favor of native `.formStyle(.grouped)`, `Table`, and flat `MetricTile` surfaces. `BandwagonCore` gains in-place account updates and structured action feedback so the app target localizes every user-facing banner without altering `BandwagonAPI` contracts.

**Tech Stack:** Swift 6.0, SwiftUI (macOS 15.0 deployment target, macOS 27.2 SDK), AppKit (`NSPasteboard`, `NSOpenPanel`, `NSWorkspace`), Observation (`@Observable`), Swift Testing (`Testing`), XcodeGen (`project.yml`), String Catalog (`Localizable.xcstrings`).

**Spec:** `docs/superpowers/specs/2026-12-06-hig-ui-refactor-design.md`

## Global Constraints

- Deployment target remains `macOS 15.0` (`project.yml`, `Swift 6.0`); macOS 26+ API calls require `#available(macOS 26.0, *)` with macOS 15 fallback.
- `BandwagonAPI` REST client contracts and endpoints remain unchanged.
- `CommandGroup(after: .appInfo)` keeps `"Check for Updates…"`; `CommandGroup(replacing: .help)` keeps `"What's New in BandwagonKit"` opening `WhatsNewSheetView`.
- Zero hardcoded user-visible strings: every label, button, alert, banner, and placeholder maps to `BandwagonKit/Resources/Localizable.xcstrings` with both `en` and `zh-Hans`.
- Zero `.rounded` titles, zero glowing status dots, zero iOS `.confirmationDialog` confirmations on macOS, zero `GlassCard` panels in detail content views.
- Every view follows MV data flow, dedicated subview structs, and top-to-bottom property ordering (`@Environment`, `let`, `@State`, computed non-view `var`, `init`, `body`, helpers).

## Review Focus

1. **Blank or shell-special values in Custom Terminal command**: Empty `customTerminalCommand` falls back to `Terminal.app`; hostnames/users with shell metacharacters receive single-quote POSIX escaping so `/bin/zsh -c` cannot execute injected tokens. (Pinned in Task 2.)
2. **Editing a server while cached metrics exist**: Renaming a server or changing `customSSHPort` preserves cached `liveInfo` and `serviceInfo` in `[UUID: VPSManager]` without blanking the dashboard; changing the API key verifies via `getServiceInfo()` before overwriting Keychain and updates `manager.client`. (Pinned in Task 1 & Task 4.)
3. **Switching servers on non-Dashboard tabs**: Selecting another server in the sidebar while viewing Snapshots, Migration, System, Network, or Security triggers `.task(id: manager.id)` to load the new server's data and clears stale transient sheet/selection state. (Pinned in Task 5 & Task 6.)
4. **Zero-server and deselected states**: With zero accounts, the sidebar shows no truncated text row and the detail canvas presents `ContentUnavailableView` with a working `"Add Server…"` button; deleting the last server returns cleanly to that state and stops polling. (Pinned in Task 4 & Task 5.)
5. **Narrow minimum window (`960 × 580`) in English and Chinese**: Toolbar title, 6-segment picker, and icon-only trailing buttons stay legible without colliding with traffic lights or overflowing into clipping. (Pinned in Task 5 & Task 7.)

---

## File Structure

- **Modify**: `Packages/BandwagonCore/Sources/BandwagonCore/Services/VPSManager.swift` — add `VPSActionKind`, `VPSActionFeedback`, `lastFeedback`, `clearFeedback()`, `hasLoadedLiveInfo`, `updateAccount(_:apiKey:)`.
- **Modify**: `Packages/BandwagonCore/Tests/BandwagonCoreTests/BandwagonCoreTests.swift` — add unit tests for `updateAccount`, `clearFeedback`, and structured feedback.
- **Create**: `Packages/BandwagonCore/Sources/BandwagonCore/Services/CustomTerminalCommandBuilder.swift` — pure POSIX shell-escaping command builder for custom terminal templates.
- **Modify**: `BandwagonKit/Platform/TerminalLauncher.swift` — execute `.custom` templates via `/bin/zsh -c` using `CustomTerminalCommandBuilder` with `Terminal.app` fallback.
- **Create**: `BandwagonKit/Views/Shared/FeedbackBanner.swift` — dismissible inline error/feedback banner and localized presentation helper for `VPSActionFeedback` / `BWGError`.
- **Create**: `BandwagonKit/Views/Shared/MetricTile.swift` — flat macOS surface container for dashboard metrics.
- **Modify**: `BandwagonKit/Views/Shared/StatusBadge.swift` — flat semantic dot and caption capsule without glow shadow.
- **Modify**: `BandwagonKit/Views/Shared/WhatsNewSheetView.swift` — SF Pro typography, dynamic bundle version, app icon.
- **Delete**: `BandwagonKit/Views/Shared/GlassCard.swift` — retired after all consumers migrate.
- **Create**: `BandwagonKit/Views/Sidebar/EditVPSView.swift` — grouped `Form` modal sheet to edit name, custom SSH port, and optional verified API key.
- **Modify**: `BandwagonKit/Views/Sidebar/AddVPSView.swift` — grouped `Form` modal sheet with explicit labels and macOS button bar.
- **Modify**: `BandwagonKit/Views/Sidebar/SidebarView.swift` — clean server list, cached status/IP subtitle, full context menu, macOS `.alert` deletion, zero empty-state prose row.
- **Create**: `BandwagonKit/App/AppAppearance.swift` — `AppAppearance` (`system`, `light`, `dark`) enum mapping to `ColorScheme?` and `NSAppearance?`.
- **Modify**: `BandwagonKit/App/BandwagonKitApp.swift` — single `Window` scene, `[UUID: VPSManager]` cache, hoisted Add/Edit sheet orchestration, `AppAppearance` application via `NSApp.appearance` + `.preferredColorScheme`, `⌘N` / `⌘R` / `Appearance` menu commands, window size bounds.
- **Modify**: `BandwagonKit/Views/MainContentView.swift` — `ContentUnavailableView` with CTA, `.navigationTitle` / `.navigationSubtitle`, `.principal` segmented `Picker`, `.primaryAction` SSH/Power/Refresh/Add toolbar items, unified `FeedbackBanner`.
- **Modify**: `BandwagonKit/Views/Dashboard/ResourceGaugeView.swift` — `MetricTile`-based semantic gauge with `.monospacedDigit()` and zero-width 0% bar.
- **Modify**: `BandwagonKit/Views/Dashboard/VPSInfoCardView.swift` — grouped `Form` / `LabeledContent` server details with copyable monospaced fields.
- **Modify**: `BandwagonKit/Views/Dashboard/DashboardView.swift` — compact status/action bar, responsive metric grid, `.task(id: manager.id)`.
- **Delete**: `BandwagonKit/Views/Dashboard/PowerControlsView.swift` — replaced by toolbar Power menu + compact overview actions.
- **Modify**: `BandwagonKit/Views/Snapshots/SnapshotsView.swift` — native `Table`, create sheet, macOS `.alert` Restore & Delete, `.task(id: manager.id)`.
- **Modify**: `BandwagonKit/Views/Migration/MigrationView.swift` — grouped `Form`, macOS `.alert` naming target facility, `.task(id: manager.id)`.
- **Modify**: `BandwagonKit/Views/System/SystemView.swift` — grouped `Form` with Identity / OS / Credentials sections, labeled `Picker`, macOS `.alert` confirmations, `.task(id: manager.id)`.
- **Modify**: `BandwagonKit/Views/Network/NetworkView.swift` — grouped `Form` with IPv4/IPv6 badges, copy buttons, `Allocate IPv6 Address`, macOS `.alert` IPv6 release.
- **Modify**: `BandwagonKit/Views/Security/SecurityView.swift` — grouped `Form` with Rate Limits, SSH Keys + copy, and structured Audit Log, `.task(id: manager.id)`.
- **Modify**: `BandwagonKit/Views/Settings/SettingsView.swift` — unpadded native `TabView`, grouped `Form` General tab with Custom Terminal command editor + `Choose App…` (`NSOpenPanel`), dynamic About tab.
- **Modify**: `BandwagonKit/Resources/Localizable.xcstrings` — complete `en` and `zh-Hans` catalog for every user-visible string.

---

### Task 1: BandwagonCore In-Place Account Updates and Structured Action Feedback

**Files:**
- Modify: `Packages/BandwagonCore/Sources/BandwagonCore/Services/VPSManager.swift`
- Test: `Packages/BandwagonCore/Tests/BandwagonCoreTests/BandwagonCoreTests.swift`

**Interfaces:**
- Produces in `BandwagonCore`:
  - `public enum VPSActionKind: String, Sendable, Equatable` (`start`, `stop`, `restart`, `forceStop`, `createSnapshot`, `deleteSnapshot`, `restoreSnapshot`, `migration`, `reinstallOS`, `resetRootPassword`, `setHostname`, `setPTR`, `addIPv6`, `deleteIPv6`)
  - `public struct VPSActionFeedback: Sendable, Equatable` (`public let action: VPSActionKind?`, `public let isError: Bool`, `public let detail: String?`)
  - `VPSManager.account` and `VPSManager.client` as `public private(set) var`
  - `VPSManager.lastFeedback: VPSActionFeedback?`
  - `VPSManager.hasLoadedLiveInfo: Bool`
  - `VPSManager.updateAccount(_ account: VPSAccount, apiKey: String? = nil)`
  - `VPSManager.clearFeedback()`

- [ ] **Step 1: Write failing unit tests in `Packages/BandwagonCore/Tests/BandwagonCoreTests/BandwagonCoreTests.swift`**

Add tests inside `BandwagonCoreTests`:
```swift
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
```

- [ ] **Step 2: Run tests to confirm compile failure**

Run: `swift test --package-path Packages/BandwagonCore`
Expected: FAIL citing missing `updateAccount`, `hasLoadedLiveInfo`, `VPSActionFeedback`, `clearFeedback`.

- [ ] **Step 3: Implement `VPSActionKind`, `VPSActionFeedback`, `updateAccount`, `hasLoadedLiveInfo`, and `clearFeedback` in `VPSManager.swift`**

Update `VPSManager.swift`:
- Define `VPSActionKind` and `VPSActionFeedback` as top-level public types in `VPSManager.swift`.
- Change `public let account: VPSAccount` and `public let client: BWGClient` to `public private(set) var`.
- Add `public var lastFeedback: VPSActionFeedback?` and `public var hasLoadedLiveInfo: Bool { liveInfo != nil }`.
- Implement `public func updateAccount(_ account: VPSAccount, apiKey: String? = nil)` replacing `self.account` and, when `apiKey` is non-empty, rebuilding `self.client = BWGClient(veid: account.veid, apiKey: trimmedKey)`.
- Implement `public func clearFeedback()` clearing `errorMessage`, `actionFeedbackMessage`, and `lastFeedback`.
- Update `executeAction(kind:name:_:)` and load methods to populate `lastFeedback` alongside `errorMessage`/`actionFeedbackMessage`.

- [ ] **Step 4: Run package tests to verify pass**

Run: `swift test --package-path Packages/BandwagonCore && swift test --package-path Packages/BandwagonAPI`
Expected: All tests PASS.

- [ ] **Step 5: Commit**

```bash
git add Packages/BandwagonCore/Sources/BandwagonCore/Services/VPSManager.swift Packages/BandwagonCore/Tests/BandwagonCoreTests/BandwagonCoreTests.swift
git commit -m "feat(core): add in-place account update and structured action feedback"
```

---

### Task 2: Real Custom Terminal Support (`CustomTerminalCommandBuilder` + `TerminalLauncher.swift`)

**Files:**
- Create: `Packages/BandwagonCore/Sources/BandwagonCore/Services/CustomTerminalCommandBuilder.swift`
- Test: `Packages/BandwagonCore/Tests/BandwagonCoreTests/BandwagonCoreTests.swift`
- Modify: `BandwagonKit/Platform/TerminalLauncher.swift`

**Interfaces:**
- Produces in `BandwagonCore`:
  - `public enum CustomTerminalCommandBuilder` with:
    - `public static let defaultPlaceholder = "open -a \"Warp\" --args ssh -p {port} {user}@{host}"`
    - `public static func shellQuote(_ value: String) -> String`
    - `public static func buildCommand(template: String, host: String, port: Int, user: String) -> String?` (returns `nil` for blank templates; replaces `{host}`, `{port}`, `{user}` with POSIX single-quoted values)
    - `public static func suggestedTemplate(forApplicationURL url: URL) -> String` (maps `.app` bundle selection to `open -a "<AppName>" --args ssh -p {port} {user}@{host}`)
- Produces in `BandwagonKit`:
  - `TerminalLauncher.launchSSH(host:port:user:terminal:customCommandTemplate:)`

- [ ] **Step 1: Write failing unit tests for `CustomTerminalCommandBuilder` in `BandwagonCoreTests.swift`**

```swift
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
```

- [ ] **Step 2: Run tests to verify failure**

Run: `swift test --package-path Packages/BandwagonCore`
Expected: FAIL citing unresolved `CustomTerminalCommandBuilder`.

- [ ] **Step 3: Implement `CustomTerminalCommandBuilder.swift` and update `BandwagonKit/Platform/TerminalLauncher.swift`**

- Create `CustomTerminalCommandBuilder` in `BandwagonCore` using POSIX single-quote escaping (`'` -> `'\''`).
- Update `TerminalLauncher.launchSSH` to accept optional `customCommandTemplate: String? = nil` and import `BandwagonCore`.
- For `.custom`: resolve `customCommandTemplate ?? UserDefaults.standard.string(forKey: "customTerminalCommand") ?? ""`. If `CustomTerminalCommandBuilder.buildCommand(...)` returns a command string, spawn `/bin/zsh -c <command>` via `Process` with `BWG_SSH_HOST`, `BWG_SSH_PORT`, and `BWG_SSH_USER` merged into `ProcessInfo.processInfo.environment`. If blank, fall back to `launchTerminalApp(command: sshCommand)`.

- [ ] **Step 4: Run package tests and macOS build**

Run: `swift test --package-path Packages/BandwagonCore && xcodebuild -scheme BandwagonKit -destination 'platform=macOS' build`
Expected: All tests PASS and BUILD SUCCEEDED.

- [ ] **Step 5: Commit**

```bash
git add Packages/BandwagonCore/Sources/BandwagonCore/Services/CustomTerminalCommandBuilder.swift Packages/BandwagonCore/Tests/BandwagonCoreTests/BandwagonCoreTests.swift BandwagonKit/Platform/TerminalLauncher.swift
git commit -m "feat(ssh): implement configurable custom terminal command execution"
```

---

### Task 3: Shared Native Surface Components (`MetricTile`, `FeedbackBanner`, `StatusBadge`, `WhatsNewSheetView`)

**Files:**
- Create: `BandwagonKit/Views/Shared/MetricTile.swift`
- Create: `BandwagonKit/Views/Shared/FeedbackBanner.swift`
- Modify: `BandwagonKit/Views/Shared/StatusBadge.swift`
- Modify: `BandwagonKit/Views/Shared/WhatsNewSheetView.swift`

**Interfaces:**
- Produces:
  - `public struct MetricTile<Content: View>: View` (`init(cornerRadius: CGFloat = 10, @ViewBuilder content: () -> Content)`)
  - `public struct FeedbackBanner: View` (`init(message: String, isError: Bool, onDismiss: @escaping () -> Void)`)
  - `public enum VPSFeedbackPresenter` with `public static func message(for manager: VPSManager) -> (text: String, isError: Bool)?` mapping `VPSActionFeedback` and legacy error strings to localized `String(localized:)` messages.
  - Updated `StatusBadge(isRunning: Bool, isSuspended: Bool = false)` without drop shadow glow.
  - Updated `WhatsNewSheetView()` using SF Pro typography, dynamic `Bundle.main` version/build, and `NSApp.applicationIconImage`.

- [ ] **Step 1: Create `BandwagonKit/Views/Shared/MetricTile.swift`**

Implement `MetricTile` using `Color(nsColor: .controlBackgroundColor)`, `RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)`, and `0.5pt` `Color(nsColor: .separatorColor)` stroke border, `padding(16)`, zero drop shadow.

- [ ] **Step 2: Create `BandwagonKit/Views/Shared/FeedbackBanner.swift`**

Implement:
- `VPSFeedbackPresenter.message(for manager: VPSManager) -> (text: String, isError: Bool)?`: checks `manager.lastFeedback` first (formatting localized success/failure strings per `VPSActionKind`), falling back to `manager.errorMessage` / `manager.actionFeedbackMessage`.
- `FeedbackBanner`: compact macOS inline banner with semantic SF Symbol (`exclamationmark.triangle.fill` / `checkmark.circle.fill`), `.subheadline` text, subtle tinted surface (`Color.red.opacity(0.1)` / `Color.green.opacity(0.1)` with `0.5pt` border), and trailing dismiss `Button` (`xmark`, `.buttonStyle(.plain)`, `.help("Dismiss")`).

- [ ] **Step 3: Refactor `BandwagonKit/Views/Shared/StatusBadge.swift` and `WhatsNewSheetView.swift`**

- `StatusBadge`: remove `.shadow(...)` glow; keep flat 7pt `Circle()`, `.caption.weight(.medium)`, capsule background `statusColor.opacity(0.12)`.
- `WhatsNewSheetView`: replace `.rounded` heading with `.title.weight(.semibold)` (SF Pro), replace generic blue SF symbol with `Image(nsImage: NSApp.applicationIconImage)` (`64 × 64`), display dynamic version string from `Bundle.main.infoDictionary` (`CFBundleShortVersionString` & `CFBundleVersion`), remove hardcoded `"Tahoe Edition"` text.

- [ ] **Step 4: Regenerate Xcode project and build**

Run: `xcodegen generate && xcodebuild -scheme BandwagonKit -destination 'platform=macOS' build`
Expected: BUILD SUCCEEDED.

- [ ] **Step 5: Commit**

```bash
git add BandwagonKit/Views/Shared/MetricTile.swift BandwagonKit/Views/Shared/FeedbackBanner.swift BandwagonKit/Views/Shared/StatusBadge.swift BandwagonKit/Views/Shared/WhatsNewSheetView.swift BandwagonKit.xcodeproj
git commit -m "feat(ui): add native MetricTile, FeedbackBanner, and refine shared views"
```

---

### Task 4: Single-Window App Root, Appearance Switching, Manager Cache, Sidebar, and Add/Edit Server Sheets

**Files:**
- Create: `BandwagonKit/App/AppAppearance.swift`
- Create: `BandwagonKit/Views/Sidebar/EditVPSView.swift`
- Modify: `BandwagonKit/Views/Sidebar/AddVPSView.swift`
- Modify: `BandwagonKit/Views/Sidebar/SidebarView.swift`
- Modify: `BandwagonKit/App/BandwagonKitApp.swift`

**Interfaces:**
- Consumes: `VPSManager.updateAccount(_:apiKey:)`, `VPSManager.hasLoadedLiveInfo`, `TerminalLauncher.shared.launchSSH(...)`
- Produces:
  - `public enum AppAppearance: String, CaseIterable, Identifiable, Sendable` (`system`, `light`, `dark`) with `localizedTitleKey: LocalizedStringKey`, `colorScheme: ColorScheme?`, `nsAppearance: NSAppearance?`, and `@MainActor func apply()`
  - `AddVPSView(accountStore: AccountStore, onAdded: ((VPSAccount) -> Void)? = nil)`
  - `EditVPSView(account: VPSAccount, accountStore: AccountStore, manager: VPSManager?)`
  - `SidebarView(accountStore: AccountStore, managers: [UUID: VPSManager], onSelectAccount: (VPSAccount?) -> Void, onEditAccount: (VPSAccount) -> Void, onDeleteAccount: (VPSAccount) -> Void)`
  - `BandwagonKitApp` hosting single `Window("BandwagonKit", id: "main")` with `[UUID: VPSManager]` cache, hoisted `showAddServerSheet` and `editingAccount`, `AppAppearance` synchronization, `⌘N` (`New Server…`), and `⌘R` (`Refresh`).

- [ ] **Step 1: Refactor `BandwagonKit/Views/Sidebar/AddVPSView.swift`**

Rebuild using native macOS modal layout:
- Header bar + `Form { Section("Connection") { TextField("VEID", ...) ; SecureField("API Key", ...) } Section("Optional") { TextField("Server Name", ...) ; TextField("SSH Port", ...) } }.formStyle(.grouped)`.
- Inline error banner inside form when verification fails.
- Standard bottom bar (`Cancel` `.keyboardShortcut(.cancelAction)` + `Verify & Add` `.borderedProminent` `.keyboardShortcut(.defaultAction)` with inline `ProgressView` while verifying).
- Width `440pt`. Call `onAdded?(addedAccount)` on success before `dismiss()`.

- [ ] **Step 2: Create `BandwagonKit/Views/Sidebar/EditVPSView.swift`**

Implement native grouped `Form` modal sheet (`width: 440`):
- `Section("Server")`: `TextField("Server Name", text: $serverName)`, `LabeledContent("VEID") { Text(account.veid).monospaced() }`, `TextField("SSH Port", text: $sshPort)`.
- `Section("Credentials")`: `SecureField("New API Key (Optional)", text: $newAPIKey)` with footer explaining blank keeps current Keychain key.
- When `newAPIKey` trimmed is non-empty: run `BWGClient(veid: account.veid, apiKey: trimmedKey).getServiceInfo()` with progress spinner before saving; on error display inline banner without closing.
- Save calls `accountStore.updateAccount(updated, newApiKey: trimmedKeyOrNil)` and `manager?.updateAccount(updated, apiKey: trimmedKeyOrNil)`.

- [ ] **Step 3: Refactor `BandwagonKit/Views/Sidebar/SidebarView.swift`**

- Remove the empty-state prose `VStack` inside `Section("Servers")` (when `accounts.isEmpty`, render an empty `List` with zero truncated text rows).
- Remove `.toolbar` `+` button from sidebar (eliminating traffic-light crowding).
- Render each `VPSAccount` in `Section("Servers")` via dedicated `SidebarServerRow` subview:
  - 8pt flat status circle (`green` running, `orange` suspended, `red` stopped when `manager?.hasLoadedLiveInfo == true`, else `Color.secondary.opacity(0.35)`).
  - Primary line: `account.name` (`.body.weight(.medium)`, `.lineLimit(1)`).
  - Secondary line: `manager?.ipAddress` when loaded (not `"—"`), else `"VEID \(account.veid)"` in `.caption`, `.secondary`, `.monospacedDigit()`, `.lineLimit(1)`.
- Add row `.contextMenu`: `Open SSH`, `Copy IP Address` (disabled when no IP loaded), `Edit Server…`, `Divider()`, destructive `Delete Server…`.
- Replace `.confirmationDialog` with macOS `.alert("Delete Server?", isPresented: ..., presenting: accountToDelete)` displaying server name and destructive `"Delete"` button.

- [ ] **Step 4: Create `BandwagonKit/App/AppAppearance.swift` and update `BandwagonKit/App/BandwagonKitApp.swift`**

- Create `AppAppearance` (`system`, `light`, `dark`) mapping to `ColorScheme?` (`nil`, `.light`, `.dark`) and `NSAppearance?` (`nil`, `NSAppearance(named: .aqua)`, `NSAppearance(named: .darkAqua)`), plus `@MainActor func apply()` assigning `NSApp?.appearance = nsAppearance`.
- Switch `WindowGroup` to `Window("BandwagonKit", id: "main")` with `.defaultSize(width: 1120, height: 720)` and `.frame(minWidth: 960, minHeight: 580)` on the `NavigationSplitView`.
- Observe `@AppStorage("appAppearance") private var appAppearanceRaw: String = AppAppearance.system.rawValue`, apply `selectedAppearance.apply()` on appear and `.onChange`, and attach `.preferredColorScheme(selectedAppearance.colorScheme)` on both main content and `SettingsView`.
- Store `@State private var managers: [UUID: VPSManager] = [:]`, `@State private var showAddServerSheet = false`, `@State private var editingAccount: VPSAccount?`.
- Resolve `activeManager` via `managers[accountStore.selectedAccountID]` (lazily creating and storing `VPSManager` on first selection; deleting an account removes its entry from `managers` and stops polling when none remains).
- Keep `CommandGroup(after: .appInfo)` (`Check for Updates…`) and `CommandGroup(replacing: .help)` (`What's New in BandwagonKit`).
- Add `CommandGroup(replacing: .newItem)` (`New Server…`, `⌘N`) and `CommandGroup(after: .toolbar)` (`Refresh`, `⌘R`, disabled when `activeManager == nil`, plus an `Appearance` picker submenu for `System` / `Light` / `Dark`).
- Pass `onAddServer: { showAddServerSheet = true }` into `MainContentView` (update temporary callsite compatibility as needed before Task 5 completes).

- [ ] **Step 5: Regenerate Xcode project and build**

Run: `xcodegen generate && xcodebuild -scheme BandwagonKit -destination 'platform=macOS' build`
Expected: BUILD SUCCEEDED.

- [ ] **Step 6: Commit**

```bash
git add BandwagonKit/App/BandwagonKitApp.swift BandwagonKit/Views/Sidebar/AddVPSView.swift BandwagonKit/Views/Sidebar/EditVPSView.swift BandwagonKit/Views/Sidebar/SidebarView.swift BandwagonKit.xcodeproj
git commit -m "feat(shell): switch to single Window, manager cache, clean sidebar, and EditVPSView"
```

---

### Task 5: Unified Window Chrome (`MainContentView`) and Overview Screen (`Dashboard`)

**Files:**
- Modify: `BandwagonKit/Views/MainContentView.swift`
- Modify: `BandwagonKit/Views/Dashboard/ResourceGaugeView.swift`
- Modify: `BandwagonKit/Views/Dashboard/VPSInfoCardView.swift`
- Modify: `BandwagonKit/Views/Dashboard/DashboardView.swift`
- Delete: `BandwagonKit/Views/Dashboard/PowerControlsView.swift`

**Interfaces:**
- Consumes: `MetricTile`, `FeedbackBanner`, `VPSFeedbackPresenter`, `StatusBadge`, `TerminalLauncher.shared.launchSSH(...)`
- Produces:
  - `ServerTab` enum with concise labels: `.dashboard` (`"Overview"`), `.snapshots` (`"Snapshots"`), `.migration` (`"Migration"`), `.system` (`"System"`), `.network` (`"Network"`), `.security` (`"Security"`).
  - `MainContentView(manager: VPSManager?, hasAnyServer: Bool, onAddServer: @escaping () -> Void)`

- [ ] **Step 1: Refactor `BandwagonKit/Views/MainContentView.swift`**

- Remove custom `HStack` tab bar and `.background(.bar)` strip.
- When `manager == nil`: render native `ContentUnavailableView`:
  - `hasAnyServer == false`: `Label("No Servers", systemImage: "server.rack")`, description `"Add a BandwagonHost VPS with your VEID and API Key to monitor and manage it."`, actions: `Button("Add Server…", action: onAddServer).buttonStyle(.borderedProminent)`.
  - `hasAnyServer == true`: `Label("No Server Selected", systemImage: "server.rack")`, description `"Select a server from the sidebar."`.
- When `manager != nil`:
  - Set `.navigationTitle(manager.account.name)` and `.navigationSubtitle(subtitleText)` (`"\(ip) · \(location)"` when loaded, else `"VEID \(manager.account.veid)"`).
  - Render optional `FeedbackBanner` (via `VPSFeedbackPresenter.message(for: manager)`) above the active tab content with smooth animation and `manager.clearFeedback()` on dismiss.
  - Attach unified `.toolbar`:
    - `ToolbarItem(placement: .principal)`: `Picker("Section", selection: $selectedTab)` with `.pickerStyle(.segmented)` and `.labelsHidden()`.
    - `ToolbarItemGroup(placement: .primaryAction)`:
      - `Menu` for Open SSH (`terminal` icon, `primaryAction` launches preferred terminal, menu items list all `TerminalAppType.allCases` with checkmark, disabled when `manager.ipAddress == "—"`).
      - `Menu` for Power (`power` icon): `Start`, `Stop`, `Restart`, `Divider()`, destructive `Force Stop…` (sets `showForceStopAlert = true`).
      - `Button` for Refresh (`arrow.clockwise`, `.help("Refresh")`, disabled while refreshing; reloads active tab + `refreshAll()`).
      - `Button` for Add Server (`plus`, `.help("Add Server")`, triggers `onAddServer`).
  - Attach macOS `.alert("Force Stop Server?", isPresented: $showForceStopAlert)` calling `manager.forceStop()`.
  - Also attach the `Add Server` toolbar button on the empty state so `+` works cleanly in both states.

- [ ] **Step 2: Refactor `BandwagonKit/Views/Dashboard/ResourceGaugeView.swift`**

- Replace `GlassCard` with `MetricTile`.
- Replace pastel rounded icon tile with muted monochrome SF Symbol (`13pt`, `.secondary`).
- Replace `.rounded` percentage with `.font(.title2.weight(.semibold)).monospacedDigit()`.
- Replace `GeometryReader` rainbow gradient pill (with 6pt stub) with flat 6pt track (`Color.secondary.opacity(0.14)`) and semantic fill (`Color.accentColor` < 75%, `.orange` 75–89%, `.red` ≥ 90%) whose width reaches `0` at `0%` without a fake stub.
- Add `.monospacedDigit()` on detail and sub-detail text.

- [ ] **Step 3: Refactor `BandwagonKit/Views/Dashboard/VPSInfoCardView.swift` and `DashboardView.swift`; delete `PowerControlsView.swift`**

- `VPSInfoCardView`: replace `GlassCard` + custom `Grid` + `DispatchQueue.main.asyncAfter` with a clean grouped macOS section (`LabeledContent` rows inside native grouped surface / `Form`) showing IP Address (monospaced + `.textSelection(.enabled)` + async-Task copy button), Location, Operating System, Hostname (monospaced + selectable), SSH Port (monospaced), and Plan (when present). Remove duplicate `"Open SSH"` prominent button (owned by toolbar).
- `DashboardView`:
  - Remove duplicate big `.rounded` title header, duplicate Refresh button, and local feedback banner (owned by `MainContentView`).
  - Add compact top status bar (`StatusBadge`, optional VM type/plan caption, `"Updated <time>"` `.monospacedDigit()`, plus compact trailing inline power controls `Start` / `Restart` / `Stop` at `.controlSize(.small)` so power state stays clear without a stretched full-width bar).
  - Render adaptive metric grid (`GridItem(.adaptive(minimum: 220, maximum: 420), spacing: 14)`).
  - Bind initial fetch to `.task(id: manager.id)` so switching servers loads uninitialized managers.
- Delete `BandwagonKit/Views/Dashboard/PowerControlsView.swift`.

- [ ] **Step 4: Regenerate Xcode project and build**

Run: `xcodegen generate && xcodebuild -scheme BandwagonKit -destination 'platform=macOS' build`
Expected: BUILD SUCCEEDED.

- [ ] **Step 5: Commit**

```bash
git add BandwagonKit/Views/MainContentView.swift BandwagonKit/Views/Dashboard BandwagonKit.xcodeproj
git commit -m "feat(dashboard): adopt unified toolbar navigation and native overview surfaces"
```

---

### Task 6: Sub-Views Refactor (`Snapshots`, `Migration`, `System`, `Network`, `Security`, `Settings`) & Retire `GlassCard`

**Files:**
- Modify: `BandwagonKit/Views/Snapshots/SnapshotsView.swift`
- Modify: `BandwagonKit/Views/Migration/MigrationView.swift`
- Modify: `BandwagonKit/Views/System/SystemView.swift`
- Modify: `BandwagonKit/Views/Network/NetworkView.swift`
- Modify: `BandwagonKit/Views/Security/SecurityView.swift`
- Modify: `BandwagonKit/Views/Settings/SettingsView.swift`
- Delete: `BandwagonKit/Views/Shared/GlassCard.swift`

**Interfaces:**
- Consumes: `CustomTerminalCommandBuilder`, `TerminalAppType`, `VPSManager` async loaders & actions
- Produces: Native macOS grouped `Form` / `Table` views with `.task(id: manager.id)` reloads, `ContentUnavailableView` empty states, macOS `.alert` confirmations, and functional Custom Terminal configuration in `SettingsView`.

- [ ] **Step 1: Refactor `BandwagonKit/Views/Snapshots/SnapshotsView.swift`**

- Use `.task(id: manager.id)` with local `isLoadingSnapshots` state.
- Compact header bar with `"Create Snapshot…"` (`.borderedProminent`) button (or clean top bar without `.rounded` giant title).
- Render native macOS `Table(manager.snapshots)` with columns: `Snapshot` (`fileName` + description subtitle), `OS`, `Size` (`ByteCountFormatter` + `.monospacedDigit()`), and `Actions` (`Restore` + destructive `Delete` buttons).
- Show `ProgressView` while loading; native `ContentUnavailableView` with `"Create Snapshot…"` button when empty.
- Rebuild create sheet as grouped `Form` with `.cancelAction` / `.defaultAction`, clearing description on dismiss.
- Use macOS `.alert` for both Restore Snapshot and Delete Snapshot (with snapshot filename in message).

- [ ] **Step 2: Refactor `BandwagonKit/Views/Migration/MigrationView.swift`**

- Rebuild using `Form { ... }.formStyle(.grouped)` with `.task(id: manager.id)` and `isLoadingLocations` state.
- `Section("Current Facility")`: `LabeledContent` showing location description and facility code (`.monospaced()`).
- `Section("Available Destinations")`: rows with facility name, code subtitle, semantic `"Current"` capsule tag for `isCurrent`, or `"Migrate…"` button.
- Show `ProgressView` while loading; `ContentUnavailableView` when empty.
- Replace `.confirmationDialog` with macOS `.alert("Migrate Server?", ...)` displaying target facility name.

- [ ] **Step 3: Refactor `BandwagonKit/Views/System/SystemView.swift`**

- Rebuild using `Form { ... }.formStyle(.grouped)` with `.task(id: manager.id)` (resetting `newHostname`, `newPTR`, and `selectedOS` when `manager.id` changes):
  - `Section("Identity")`: Hostname row (`TextField` + `Save`), PTR Record row (`TextField` + `Save`).
  - `Section("Operating System")` with destructive warning footer: labeled `Picker("OS Template", selection: $selectedOS)` + destructive `"Reinstall OS…"` button.
  - `Section("Credentials")`: `LabeledContent("Root Password")` + destructive `"Reset Password…"` button.
- Replace both `.confirmationDialog` modifiers with native macOS `.alert` dialogs (Reinstall OS alert names `selectedOS`).

- [ ] **Step 4: Refactor `BandwagonKit/Views/Network/NetworkView.swift`**

- Rebuild using `Form { ... }.formStyle(.grouped)`:
  - `Section("Allocated IP Addresses")` with `Allocate IPv6 Address` button (disabled when `manager.serviceInfo?.locationIpv6Ready == false` or `manager.isPerformingAction`).
  - Each IP row: protocol tag (`IPv4` / `IPv6`), monospaced IP (`.textSelection(.enabled)`), inline Copy button with transient checkmark, and destructive Release button for IPv6.
  - Show `ContentUnavailableView` when IP list is empty.
  - Replace `.confirmationDialog` with native macOS `.alert("Release IPv6 Address?", ...)`.

- [ ] **Step 5: Refactor `BandwagonKit/Views/Security/SecurityView.swift`**

- Rebuild using `Form { ... }.formStyle(.grouped)` with `.task(id: manager.id)` and `isLoadingSecurity` state:
  - `Section("API Rate Limits")`: `LabeledContent("Remaining (15 min)")` and `LabeledContent("Remaining (24 hours)")` with `.monospacedDigit()`.
  - `Section("Registered SSH Keys")`: rows with key name, truncated monospaced preview, and Copy Key button (or clean empty text).
  - `Section("Audit Log")`: structured rows with action type, details, monospaced IP, and formatted date (`.monospacedDigit()`, `.textSelection(.enabled)`), letting `Form` draw native separators with zero stray trailing divider.

- [ ] **Step 6: Refactor `BandwagonKit/Views/Settings/SettingsView.swift` with Appearance & Custom Terminal UI**

- Remove outer `.padding(20)` around `TabView` so macOS Settings chrome renders cleanly; set sensible frame (`width: 480`, dynamic height or `minHeight: 280`).
- **General Tab**: `Form { ... }.formStyle(.grouped)`:
  - `Picker("Appearance", selection: $appAppearanceRaw)` with `.pickerStyle(.segmented)` offering `System`, `Light`, `Dark` (calling `AppAppearance.apply()` on change).
  - `Picker("Preferred Terminal", selection: $preferredTerminal)` listing all `TerminalAppType.allCases` (including `Custom`).
  - When `preferredTerminal == TerminalAppType.custom.rawValue`, show:
    - `TextField("Custom Command", text: $customTerminalCommand, prompt: Text(CustomTerminalCommandBuilder.defaultPlaceholder))` (`@AppStorage("customTerminalCommand")`).
    - `HStack` with `"Choose App…"` button opening `NSOpenPanel` filtered to `.application` bundles (prefilling `CustomTerminalCommandBuilder.suggestedTemplate(forApplicationURL:)`) and helper caption listing `{user}`, `{host}`, `{port}` tokens.
  - `Picker("Auto-Refresh Interval", selection: $autoRefreshInterval)` (15s, 30s, 60s, Disabled).
- **About Tab**: `Image(nsImage: NSApp.applicationIconImage)` (`64 × 64`), app name, dynamic `CFBundleShortVersionString` / `CFBundleVersion` from `Bundle.main`, and `"Check for Updates…"` button.

- [ ] **Step 7: Delete `BandwagonKit/Views/Shared/GlassCard.swift`, regenerate Xcode project, and build**

Run: `rm BandwagonKit/Views/Shared/GlassCard.swift && xcodegen generate && xcodebuild -scheme BandwagonKit -destination 'platform=macOS' build`
Expected: BUILD SUCCEEDED with zero references to `GlassCard`.

- [ ] **Step 8: Commit**

```bash
git add -A BandwagonKit/Views BandwagonKit.xcodeproj
git commit -m "feat(views): migrate sub-views and settings to native macOS forms and tables"
```

---

### Task 7: Complete Localization (`Localizable.xcstrings`), Full Verification, and Live Visual Inspection

**Files:**
- Modify: `BandwagonKit/Resources/Localizable.xcstrings`

**Interfaces:**
- Consumes: All localized string keys introduced or retained across Tasks 3–6.
- Produces: Complete `en` and `zh-Hans` catalog verified against a live macOS app build.

- [ ] **Step 1: Audit all user-visible strings across `BandwagonKit/` and update `BandwagonKit/Resources/Localizable.xcstrings`**

- Scan every Swift file under `BandwagonKit/` for `Text(...)`, `Label(...)`, `Button(...)`, `Section(...)`, `Picker(...)`, `LabeledContent(...)`, `.alert(...)`, `.help(...)`, `String(localized: ...)`, and `LocalizedStringKey(...)`.
- Add missing `zh-Hans` translations for every existing and new key (including `"No Servers"`, `"No Server Selected"`, `"Add Server…"`, `"Overview"`, `"Snapshots"`, `"Migration"`, `"System"`, `"Network"`, `"Security"`, `"Custom Command"`, `"Choose App…"`, `"Edit Server"`, all alert titles/messages, and all `VPSActionKind` feedback messages).
- Remove orphaned stale entries no longer referenced anywhere in `BandwagonKit/`.

- [ ] **Step 2: Run full test suite and clean macOS build**

Run:
```bash
swift test --package-path Packages/BandwagonAPI
swift test --package-path Packages/BandwagonCore
xcodegen generate
xcodebuild -scheme BandwagonKit -destination 'platform=macOS' build
```
Expected: All Swift package tests PASS and `BandwagonKit` builds with zero errors.

- [ ] **Step 3: Launch built `BandwagonKit.app` and perform live visual verification**

- Locate the built `.app` inside DerivedData, launch it, and inspect rendered windows (main window empty state in Light and Dark mode, `Add Server` sheet, `Settings` window with Appearance & `Custom` terminal selected, and `What's New` sheet) via screenshot capture (`read_file` on captured PNGs) to verify:
  - Zero sidebar text truncation or stray chrome artifacts.
  - Clean unified Liquid Glass toolbar and centered empty-state CTA.
  - Complete Chinese localization without mixed English leftovers.
  - Proper native macOS form padding, typography, and contrast.
- Fix any visual defects discovered during inspection before concluding.

- [ ] **Step 4: Commit final localization and any visual polish**

```bash
git add BandwagonKit/Resources/Localizable.xcstrings BandwagonKit/
git commit -m "feat(l10n): complete zh-Hans localization and visual polish for HIG refactor"
```
