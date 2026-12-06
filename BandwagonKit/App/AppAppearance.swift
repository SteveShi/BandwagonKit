import AppKit
import SwiftUI

/// 应用外观主题模式
public enum AppAppearance: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var localizedTitleKey: LocalizedStringKey {
        switch self {
        case .system: return "Follow System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    public var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    public var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }

    @MainActor
    public func apply() {
        NSApp?.appearance = nsAppearance
        for window in NSApp?.windows ?? [] {
            window.appearance = nsAppearance
            window.invalidateShadow()
            window.viewsNeedDisplay = true
            if let contentView = window.contentView {
                contentView.needsLayout = true
                contentView.needsDisplay = true
                contentView.displayIfNeeded()
            }
        }
    }
}
