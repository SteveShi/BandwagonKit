import Foundation
import SwiftUI

/// 应用界面显示语言设置
public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case english = "en"
    case simplifiedChinese = "zh-Hans"

    public var id: String { rawValue }

    public var localizedTitleKey: LocalizedStringKey {
        switch self {
        case .system: return "Follow System"
        case .english: return "English"
        case .simplifiedChinese: return "简体中文"
        }
    }

    public var resolvedIdentifier: String {
        switch self {
        case .system:
            if let systemLang = Self.systemPreferredLanguageIdentifier(),
               systemLang.lowercased().hasPrefix("zh") {
                return "zh-Hans"
            }
            return "en"
        case .english:
            return "en"
        case .simplifiedChinese:
            return "zh-Hans"
        }
    }

    public var locale: Locale {
        Locale(identifier: resolvedIdentifier)
    }

    public var bundle: Bundle {
        guard resolvedIdentifier == "zh-Hans",
              let path = Bundle.main.path(forResource: "zh-Hans", ofType: "lproj"),
              let lprojBundle = Bundle(path: path) else {
            return .main
        }
        return lprojBundle
    }

    public static var current: AppLanguage {
        let raw = UserDefaults.standard.string(forKey: "appLanguage") ?? AppLanguage.system.rawValue
        return AppLanguage(rawValue: raw) ?? .system
    }

    public func localized(_ key: String) -> String {
        guard resolvedIdentifier == "zh-Hans" else {
            return key
        }
        return bundle.localizedString(forKey: key, value: key, table: nil)
    }

    public func localizedFormat(_ key: String, _ arguments: CVarArg...) -> String {
        let format = localized(key)
        return String(format: format, locale: locale, arguments: arguments)
    }

    public func apply() {
        switch self {
        case .system:
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        case .english, .simplifiedChinese:
            UserDefaults.standard.set([rawValue], forKey: "AppleLanguages")
        }
    }

    private static func systemPreferredLanguageIdentifier() -> String? {
        if let globalLanguages = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?["AppleLanguages"] as? [String],
           let first = globalLanguages.first, !first.isEmpty {
            return first
        }
        return Locale.preferredLanguages.first
    }
}
