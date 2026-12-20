import SwiftUI
import OSLog

public enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case english = "en"
    case arabic = "ar"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .english: return "English"
        case .arabic: return "العربية"
        }
    }
    public var layoutDirection: LayoutDirection {
        self == .arabic ? .rightToLeft : .leftToRight
    }
}

public enum AccentPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case cyberCyan = "Cyber Cyan"
    case emeraldSec = "Emerald SecOps"
    case amberOps = "Amber Ops"
    case crimsonAlert = "Crimson Alert"
    case indigoCore = "Indigo Core"

    public var id: String { rawValue }

    public var color: Color {
        switch self {
        case .cyberCyan: return Color(red: 0.02, green: 0.71, blue: 0.83)
        case .emeraldSec: return Color(red: 0.06, green: 0.72, blue: 0.51)
        case .amberOps: return Color(red: 0.96, green: 0.62, blue: 0.04)
        case .crimsonAlert: return Color(red: 0.88, green: 0.11, blue: 0.28)
        case .indigoCore: return Color(red: 0.39, green: 0.40, blue: 0.95)
        }
    }
}

public enum AegisLogger {
    private static let subsystem = "com.aegis.platform"
    public static let core = Logger(subsystem: subsystem, category: "core")
    public static let security = Logger(subsystem: subsystem, category: "security")
    public static let sync = Logger(subsystem: subsystem, category: "sync")
    public static let hardware = Logger(subsystem: subsystem, category: "hardware")
    public static let network = Logger(subsystem: subsystem, category: "network")
}

public struct L10n {
    public static func text(_ en: String, ar: String, lang: AppLanguage) -> String {
        lang == .arabic ? ar : en
    }
}
