# BandwagonKit macOS HIG UI Refactor Design

Date: 2026-12-06  
Target: `BandwagonKit` macOS Application (`macOS 15.0+` deployment target, built with `macOS 27.2` SDK / `Swift 6.0`)

---

## 1. Intent and Context

BandwagonKit is a native macOS utility for monitoring and managing BandwagonHost VPS instances through the KiwiVM API. The current interface shows several visual and structural regressions against Apple macOS Human Interface Guidelines (HIG) and macOS 26+ Liquid Glass principles:

- **Broken sidebar empty state**: `SidebarView` places multi-line explanatory prose inside a narrow `List(.sidebar)` row. macOS truncates the text mid-sentence with an ellipsis and leaves stray list chrome at the bottom of the row. Both panes show redundant empty states, and the detail empty state lacks localization and an action button.
- **Misplaced Liquid Glass and duplicate chrome**: On macOS 26+, `NavigationSplitView` and the window toolbar provide system Liquid Glass. `MainContentView` adds a custom `HStack` tab strip below the titlebar, and every content screen stacks custom `GlassCard` panels with white gradient borders and drop shadows. This creates visual clutter and violates the Liquid Glass hierarchy (translucent glass belongs on navigation and toolbar chrome, while content sits on calm native surfaces).
- **Non-native toolbar, controls, and dialogs**: The `+` button sits next to traffic lights before the sidebar toggle. Refresh, Open SSH, and Power actions live inside scrolled page headers or stretched full-width button bars. Page titles use `.rounded` instead of system SF Pro. Resource bars use custom `GeometryReader` rainbow gradients with a hardcoded 6pt minimum fill at 0%. Status badges apply neon glow shadows. Destructive confirmations use iOS-style `.confirmationDialog` rather than macOS `.alert`.
- **State and localization gaps**: Sub-tabs bind loading to `.task` without `id: manager.id`, missing data reloads on server switch. Sub-tabs omit `errorMessage` and `actionFeedbackMessage` banners. `SettingsView` adds outer padding around `TabView` and hardcodes `"Version 1.0 (Build 1)"`. Multiple UI strings lack `zh-Hans` entries in `Localizable.xcstrings`.

---

## 2. Goals, Non-Goals, and Anti-Goals

### Goals
- Align window chrome, navigation, empty states, forms, tables, sheets, alerts, typography, and keyboard shortcuts with Apple macOS HIG (Sequoia + Tahoe / Liquid Glass).
- Establish clean visual hierarchy: system Liquid Glass on sidebar and unified toolbar; native grouped forms, tables, lists, and quiet metric surfaces in the detail canvas.
- Make every screen functional and consistent: unified feedback banners, loading states, empty states with actions, copy affordances, and server-switch data reloads.
- Achieve complete English (`en`) and Simplified Chinese (`zh-Hans`) coverage in `Localizable.xcstrings` with zero hardcoded user-visible strings.
- Refactor SwiftUI views into small dedicated subview structs following MV data flow and view ordering conventions.

### Non-Goals
- Changes to `BandwagonAPI` REST client contracts or KiwiVM endpoints.
- Background multi-server fleet polling across every unselected account (polling remains scoped to the active server).
- iOS / iPadOS app targets or new KiwiVM features outside existing `VPSManager` capabilities.
- Sparkle feed key provisioning or release pipeline changes.

Small internal additions to `BandwagonCore` (`VPSManager` account update helper and structured action feedback enum) fall within scope.

### Anti-Goals
- Stacking custom `.regularMaterial` cards with white stroke gradients and heavy drop shadows across content scroll views.
- Putting explanatory multi-line paragraphs inside narrow `List(.sidebar)` rows.
- Stretching power buttons to full window width or keeping a second fake tab bar under the window titlebar.
- Using `.rounded` titles, glowing status dots, rainbow pastel icon tiles, or iOS `.confirmationDialog` sheets on macOS.
- Moving `What's New in BandwagonKit` out of the Help menu or adding extra items to the About menu.

---

## 3. Constraints

- **Platform & Build**: `project.yml` keeps `macOS 15.0` deployment target and `Swift 6.0` under XcodeGen (`xcodegen generate`). Any macOS 26+ API usage requires `#available(macOS 26.0, *)` with a clean macOS 15 fallback.
- **Menu Bar Rules**:
  - `CommandGroup(after: .appInfo)` keeps `"Check for Updates…"`.
  - `CommandGroup(replacing: .help)` keeps `"What's New in BandwagonKit"` opening `WhatsNewSheetView`.
- **Localization**: Zero hardcoded user-visible strings; every new or modified label lives in `BandwagonKit/Resources/Localizable.xcstrings` with both `en` and `zh-Hans` translations.
- **Verification**: Project compiles via `xcodebuild -scheme BandwagonKit -destination 'platform=macOS' build`, Swift packages pass `swift test`, and rendered app UI undergoes direct visual inspection.

---

## 4. Approaches Considered

### Approach A (Selected): 2-Column `NavigationSplitView` + Unified Toolbar Segmented Navigation
- **Structure**: Left sidebar lists VPS accounts with clean selection and context menu. Unified window toolbar hosts server title/subtitle, centered native segmented `Picker` for the 6 server tabs (Overview, Snapshots, Migration, System, Network, Security), and trailing action controls (Open SSH menu, Power menu, Refresh, Add Server).
- **Trade-offs**: Preserves one-click multi-VPS switching and wide horizontal space for tables and 4-up/2x2 metrics, while delegating Liquid Glass to native macOS toolbar and sidebar chrome. Requires concise 1-word tab labels and a sensible minimum window width (`860pt`).

### Approach B (Rejected): Server Switcher + Feature Section Sidebar
- **Structure**: Top of sidebar provides a server dropdown `Picker`/`Menu`, with the 6 functional modules listed below in the sidebar.
- **Trade-offs**: Gives generous room for feature labels, but hides the multi-server list behind a dropdown and adds friction to monitoring multiple VPS nodes.

**Decision**: User selected **Approach A**.

---

## 5. Architecture and Screen-by-Screen Design

### 5.1 App Window, State Ownership, and Commands (`BandwagonKitApp.swift`)
- **Single-Window Scene (Design Call)**: Replace `WindowGroup` with single-window `Window("BandwagonKit", id: "main")` paired with `CommandGroup(replacing: .newItem)` for `New Server…` (`⌘N`). This eliminates `⌘N` ambiguity and aligns root-owned `AccountStore`, manager cache, and `PollingService` with macOS utility conventions (such as Passwords and Activity Monitor).
- **Window Sizing (Design Call)**: Set `.defaultSize(width: 1120, height: 720)` and `.frame(minWidth: 960, minHeight: 580)` on the main window content so the sidebar (`220–240pt`), detail title/subtitle, centered 6-segment picker, and icon-only trailing toolbar controls fit without clipping or overflow.
- **Per-Account Manager Cache & In-Place Updates (Design Call)**: Retain a `[UUID: VPSManager]` dictionary in the app root so switching between visited servers preserves loaded metrics and status without blank reloads. Add `VPSManager.updateAccount(_:apiKey:)` in `BandwagonCore` (changing `account` and `client` to `private(set) var`) so editing a server name, SSH port, or API key updates the cached manager in place without discarding loaded state; deleting an account removes its cached manager.
- **Add Server Sheet Trigger**: Hoist `showAddServerSheet` to the root scene (passing `onAddServer: () -> Void` to detail empty state and toolbar) so `⌘N`, toolbar `+`, and the empty-state CTA open the same `AddVPSView` sheet.
- **Menu Commands & Appearance**:
  - Preserve About (`Check for Updates…`) and Help (`What's New in BandwagonKit`).
  - Replace `.newItem` with `New Server…` (`⌘N`), and add `Refresh` (`⌘R`, disabled with no active server).
  - Support `AppAppearance` (`system`, `light`, `dark`) stored via `@AppStorage("appAppearance")`. Apply `NSApp.appearance` (`nil` / `.aqua` / `.darkAqua`) and `.preferredColorScheme(...)` at the app root so main window, sheets, alerts, Settings window, and Liquid Glass chrome follow the chosen theme. Expose an `Appearance` picker in `SettingsView` and a View-menu `Appearance` submenu.

### 5.2 Sidebar (`SidebarView.swift`)
- **Empty State**: Remove the hand-rolled `VStack` text row inside `Section("Servers")`. When `accountStore.accounts.isEmpty`, keep the sidebar list clean and minimal (no truncated prose paragraph in a list row; the detail pane owns the empty-state onboarding and CTA).
- **Server Rows**:
  - Render each server inside `Section("Servers")` using a clean two-line macOS sidebar row:
    - Leading subtle 8pt status indicator (`Color.green` running, `Color.orange` suspended, `Color.red` stopped when that server's manager has live data; `Color.secondary.opacity(0.4)` before initial fetch — zero drop-shadow glow).
    - Title: `account.name` in `.body` (`.medium` weight, single line).
    - Subtitle: cached primary IP when loaded, or `VEID \(account.veid)` in `.caption`, `.foregroundStyle(.secondary)`, `.monospacedDigit()`.
  - **Context Menu**: `Open SSH`, `Copy IP Address` (when available), `Edit Server…` (rename / custom SSH port via sheet), `Divider()`, destructive `Delete Server…`.
- **Sidebar Toolbar**: Remove the misplaced `.primaryAction` `+` button from the sidebar toolbar so the `+` control does not crowd traffic lights before the sidebar toggle. Place `Add Server` in the unified detail/window toolbar (or bottom sidebar accessory bar if preferred — design decision: place `+` in the unified window toolbar trailing group alongside Refresh so traffic-light spacing remains clean, plus `⌘N` and empty-state CTA).
- **Destructive Confirmation**: Replace `.confirmationDialog` with macOS `.alert("Delete Server?", ...)` displaying the server name and destructive `"Delete"` button.

### 5.3 Unified Window Chrome and Navigation (`MainContentView.swift`)
- **Empty Selection / Zero Servers**:
  - Present native `ContentUnavailableView`:
    - When `accountStore.accounts.isEmpty`: Icon `server.rack`, title `"No Servers"`, description `"Add a BandwagonHost VPS with your VEID and API Key to monitor and manage it."`, and a `.borderedProminent` `"Add Server…"` button inside the `actions:` closure.
    - When accounts exist with no selection: Icon `server.rack`, title `"No Server Selected"`, description `"Select a server from the sidebar."`.
- **Active Server Chrome**:
  - Delete the custom `HStack` tab bar and `.background(.bar)` strip.
  - Set `.navigationTitle(manager.account.name)` and `.navigationSubtitle(subtitleText)` where `subtitleText` shows `"IP · Location"` (or `"VEID \(manager.account.veid)"` before `serviceInfo` loads).
  - **Unified `.toolbar`**:
    - `ToolbarItem(placement: .principal)`: Native `Picker("Section", selection: $selectedTab)` with `.pickerStyle(.segmented)` and `.labelsHidden()`. Concise localized labels for the 6 tabs:
      - `.dashboard`: `"Overview"`
      - `.snapshots`: `"Snapshots"`
      - `.migration`: `"Migration"`
      - `.system`: `"System"`
      - `.network`: `"Network"`
      - `.security`: `"Security"`
    - `ToolbarItemGroup(placement: .primaryAction)` (icon-only standard macOS toolbar buttons with `.help(...)` tooltips so the entire trailing group stays compact at ~140–160pt):
      - **Open SSH** `Menu` (`terminal` icon; primaryAction launches preferred terminal; dropdown lists working `TerminalAppType` options with checkmark; disabled when `manager.ipAddress == "—"`).
      - **Power** `Menu` (`power` icon): `Start`, `Stop`, `Restart`, `Divider()`, destructive `Force Stop…` (opens native `.alert`). Shows `ProgressView` or disables actions while `manager.isPerformingAction` is active.
      - **Refresh** `Button` (`arrow.clockwise`, `.keyboardShortcut("r", modifiers: .command)`): reloads active tab data and live metrics; shows subtle `ProgressView` while refreshing.
      - **Add Server** `Button` (`plus`, `.help("Add Server")`): opens `AddVPSView`.
- **Unified Inline Feedback Banner & Structured Feedback (Design Call)**:
  - Place a single dismissible `FeedbackBanner` component above active tab content inside `MainContentView` so every tab (`Overview`, `Snapshots`, `Migration`, `System`, `Network`, `Security`) displays errors and action feedback with a close button (`xmark`).
  - Update `VPSManager` in `BandwagonCore` to expose structured action feedback (`VPSActionKind` + success/failure state) alongside legacy string properties so `BandwagonKit` renders localized `en` / `zh-Hans` feedback strings via `Localizable.xcstrings` (zero hardcoded English action banners in Chinese UI). Map known `BWGError` cases to localized strings in `BandwagonKit` as a presentation helper without altering `BandwagonAPI` contracts.
- **Reliable Server Switching**:
  - Key per-server tab data loads with `.task(id: manager.id)` across all views.

### 5.4 Shared Visual System (Replacing `GlassCard.swift`)
- **Retire `GlassCard.swift`**: Remove the heavy `.regularMaterial` + white linear gradient stroke + drop shadow card wrapper from content views.
- **Native Surface Hierarchy**:
  - **Navigation Chrome**: System `NavigationSplitView` sidebar and unified `.toolbar` provide native macOS Liquid Glass.
  - **Settings & Key-Value Forms**: Native `Form { Section { ... } }.formStyle(.grouped)` with `LabeledContent`.
  - **Structured Collections**: Native macOS `Table` or inset `List` / grouped `Form` rows with hairline separators and `ContentUnavailableView` empty states.
  - **Dashboard Metric Tiles**: Lightweight `MetricTile` container using `Color(nsColor: .controlBackgroundColor)` (or `.quaternary.opacity(0.5)` / `BackgroundStyle`) with `RoundedRectangle(cornerRadius: 10, style: .continuous)` and `0.5pt` `Color(nsColor: .separatorColor)` border — zero drop shadow, zero white specular stroke.
- **Typography**:
  - System SF Pro (`.default` font design) everywhere — zero `.rounded` titles.
  - `.monospacedDigit()` on all percentages, byte counts, load averages, timestamps, and rate-limit counters.
  - `.monospaced` on IP addresses, hostnames, VEIDs, SSH ports, and SSH public key snippets.
  - `.textSelection(.enabled)` on copyable server metadata, IPs, hostnames, and audit entries.
- **Color Restraint**:
  - Semantic accent color (`Color.accentColor`) for normal metric bars and primary actions.
  - Semantic status colors restricted to true states: `.green` (Running / Current), `.orange` (Warning ≥75% / Suspended / Throttled), `.red` (Critical ≥90% / Stopped / Destructive).
  - Clean `StatusBadge`: flat 7pt circle (zero `.shadow` glow) + caption text inside subtle tinted capsule or inline label.

### 5.5 Screen-by-Screen Specifications

#### 5.5.1 Overview (`DashboardView.swift`, `ResourceGaugeView.swift`, `VPSInfoCardView.swift`)
- **Compact Status Strip**: Top row displays server status (`StatusBadge`), plan/VM type tag when available, and `"Updated <time>"` timestamp in `.caption`, `.secondary`, `.monospacedDigit()`. (No huge duplicate title header or duplicate Refresh button, because the window titlebar owns both.)
- **Resource Metrics Grid**: Responsive 2x2 grid (or 4-up on wide windows via `GridItem(.adaptive(minimum: 220, maximum: 400))`) of `MetricTile` cards for **CPU Load**, **Memory**, **Disk**, and **Bandwidth**:
  - Top row: muted monochrome SF Symbol (`13pt`, `.secondary`) + `.subheadline.weight(.medium)` label on left; crisp `.title2.weight(.semibold).monospacedDigit()` percentage on right.
  - Progress bar: native `ProgressView(value: percentage, total: 1.0)` (or crisp 6pt flat track/fill bar with `0` width at `0%` — no hardcoded 6pt stub pill, no rainbow gradients). Tint uses `.accentColor` below 75%, `.orange` at 75–89%, `.red` at ≥90%.
  - Bottom row: primary usage detail (`124.5 / 512 MB`, `Load: 0.02 · 0.01 · 0.00`) in `.caption` `.secondary` `.monospacedDigit()` and optional sub-detail (`Swap: ...`, `Resets: yyyy-MM-dd`) in `.caption2` `.tertiary`.
- **Server Specifications & Quick Power**:
  - Native grouped `Form` (`LabeledContent`) or crisp grouped key-value surface listing:
    - **IP Address** (monospaced + inline copy button with transient checkmark feedback via Swift Concurrency `Task` instead of `DispatchQueue.main.asyncAfter`)
    - **Location** (`nodeLocation`)
    - **Operating System** (`osName`)
    - **Hostname** (`hostname`, monospaced)
    - **SSH Port** (`sshPort`, monospaced)
    - **Plan** (`serviceInfo?.plan`, shown when available)
  - Retire the giant full-width stretched `PowerControlsView` card. Power actions live in the toolbar **Power** menu and as a compact trailing action row (non-stretched `.controlSize(.regular)` buttons) inside the Overview status bar or Server section so power controls stay discoverable without dominating the canvas.

#### 5.5.2 Snapshots (`SnapshotsView.swift`)
- **Layout**: Full-bleed native macOS `Table` (or inset grouped list) backed by `manager.snapshots` with columns: **Snapshot** (`fileName` + optional description subtitle), **OS**, **Size** (monospaced digits), and **Actions** (`Restore` button + destructive `Delete` button with `.alert` confirmation for both Restore and Delete).
- **Primary Action**: `"Create Snapshot…"` button in a clean view header bar or contextual toolbar item.
- **Loading & Empty States**: `ProgressView` on initial load; native `ContentUnavailableView` with `"Create Snapshot…"` button when empty.
- **Create Sheet**: Native macOS modal `Form { Section { TextField("Description", ...) } }.formStyle(.grouped)` with `.cancelAction` and `.defaultAction` keyboard shortcuts, clearing input on dismiss.

#### 5.5.3 Migration (`MigrationView.swift`)
- **Layout**: Native `Form` with `.formStyle(.grouped)`:
  - `Section("Current Facility")`: `LabeledContent` showing current location name and facility ID (`monospaced`).
  - `Section("Available Destinations")`: Rows for each `BWGLocationItem` showing facility name, ID subtitle, and either a subtle `"Current"` tag (for `isCurrent`) or a `"Migrate…"` button.
- **Empty / Loading States**: `ProgressView` while loading; `ContentUnavailableView` when no destinations exist.
- **Confirmation**: macOS `.alert("Migrate Server?", ...)` naming the target facility before starting migration.

#### 5.5.4 System (`SystemView.swift`)
- **Layout**: Native `Form` with `.formStyle(.grouped)` organized into clear HIG sections:
  - `Section("Identity")`:
    - Hostname row: `LabeledContent("Hostname")` with `TextField` + `"Save"` button (disabled when blank or unchanged).
    - PTR row: `LabeledContent("PTR Record")` with `TextField` + `"Save"` button (disabled when blank or `primaryIP == nil`).
  - `Section("Operating System")`:
    - `Picker("OS Template", selection: $selectedOS)` with real label (no `.labelsHidden()` hack), plus destructive `"Reinstall OS…"` button and warning footer text (`Section { ... } footer: { Text(...) }`).
  - `Section("Credentials")`:
    - `LabeledContent("Root Password")` with description and destructive `"Reset Password…"` button.
- **Confirmations**: Native macOS `.alert` for both Reinstall OS (showing selected template name) and Reset Root Password.

#### 5.5.5 Network (`NetworkView.swift`)
- **Layout**: Native `Form` with `.formStyle(.grouped)`:
  - `Section("Allocated IP Addresses")` with header/footer explaining IPv4/IPv6 allocation:
    - Each IP row shows a semantic protocol tag (`IPv4` / `IPv6`), monospaced address (`.textSelection(.enabled)`), inline **Copy** button, and (for IPv6) a destructive **Release** (`trash`) button opening a macOS `.alert`.
  - Trailing or section action `"Allocate IPv6 Address"` button (disabled when `locationIpv6Ready == false` or action in progress).
  - Empty state using `ContentUnavailableView` when IP list is unavailable.

#### 5.5.6 Security (`SecurityView.swift`)
- **Layout**: Native `Form` with `.formStyle(.grouped)` (or grouped sections + embedded audit table):
  - `Section("API Rate Limits")`: `LabeledContent("Remaining (15 min)")` and `LabeledContent("Remaining (24 hours)")` with `.monospacedDigit()`.
  - `Section("Registered SSH Keys")`: Rows showing key name, truncated monospaced key preview, and inline **Copy Key** button; clean muted placeholder when empty.
  - `Section("Audit Log")`: Clean structured list/rows (action title, details, monospaced IP, formatted timestamp with `.monospacedDigit()`, `.textSelection(.enabled)`) without trailing extra divider after the last row.

#### 5.5.7 Sheets and Settings (`AddVPSView.swift`, `EditVPSView.swift`, `SettingsView.swift`, `WhatsNewSheetView.swift`)
- **`AddVPSView` (and new `EditVPSView`)**:
  - Native macOS sheet with `Form { Section("Connection") { ... } Section("Optional") { ... } }.formStyle(.grouped)`, explicit labels for VEID, API Key, Server Name, and SSH Port, inline error callout when verification fails, standard macOS bottom button bar (`Cancel` left / `Verify & Add` right with `.cancelAction` and `.defaultAction`), width `440pt`.
  - `EditVPSView` (Design Call): allows editing `account.name`, `account.customSSHPort`, and an optional replacement API Key. When the user provides a non-empty replacement API Key, `EditVPSView` verifies it via `BWGClient.getServiceInfo()` with an inline progress indicator and error banner before calling `accountStore.updateAccount(_:newApiKey:)` and `manager.updateAccount(_:apiKey:)`. Name and port edits without a new API Key save without network round-trip.
- **`SettingsView`**:
  - Remove outer `.padding(20)` around `TabView` so macOS Settings window toolbar tabs render natively.
  - General tab uses `Form { ... }.formStyle(.grouped)` with Appearance (`System` / `Light` / `Dark`), Preferred Terminal, and Auto-Refresh Interval pickers.
  - **Custom Terminal Support (User Requirement)**: Keep `TerminalAppType.custom` in Settings and the toolbar Open SSH menu backed by a real user setting `@AppStorage("customTerminalCommand")`. When `Preferred Terminal` equals `.custom`, `SettingsView` reveals a `Custom Command` field with placeholder guidance for `{user}`, `{host}`, and `{port}` tokens (plus a `Choose App…` button opening `NSOpenPanel` for `.app` bundles to prefill `open -a "<App>"` or executable path). `TerminalLauncher.launchSSH` substitutes shell-escaped `{user}`, `{host}`, and `{port}` values (exposing `BWG_SSH_USER`, `BWG_SSH_HOST`, `BWG_SSH_PORT` in environment) and executes the configured command via `/bin/zsh -c`, falling back to `Terminal.app` when the custom command is blank.
  - About tab reads dynamic `CFBundleShortVersionString` and `CFBundleVersion` from `Bundle.main` and renders app icon (`NSApp.applicationIconImage`) instead of a generic blue SF Symbol.
- **`WhatsNewSheetView`**:
  - Keep accessible via Help menu (`CommandGroup(replacing: .help)`).
  - Replace `.rounded` title with standard SF Pro, read dynamic version from `Bundle.main`, and use clean neutral typography and app icon.

### 5.6 Localization (`Localizable.xcstrings`)
- Audit every user-visible string across all refactored views.
- Add missing `zh-Hans` translations for every existing and new key (empty states, tab names, toolbar tooltips, alerts, network/security/migration/system labels, copy confirmations).
- Remove stale/unused keys where appropriate so `en` and `zh-Hans` stay clean and complete.

---

## 6. Left to the Builder

- Exact subview file organization inside `BandwagonKit/Views/` (following `swiftui-view-refactor`: dedicated small `View` structs, MV pattern, top-to-bottom property ordering).
- Micro-spacing, padding values, and light/dark mode contrast tuning verified against live macOS screenshots.
- `#Preview` fixtures with mock `VPSManager` / `AccountStore` states for visual verification.
- Exact `Table` vs. inset grouped `List` choice for Snapshots and Audit Log based on native macOS visual density during implementation.
