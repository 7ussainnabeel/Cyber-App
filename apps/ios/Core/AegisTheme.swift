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

public struct AegisLogoView: View {
    public var size: CGFloat
    public var accent: Color

    public init(size: CGFloat = 40, accent: Color = AccentPreset.cyberCyan.color) {
        self.size = size
        self.accent = accent
    }

    public var body: some View {
        Canvas { context, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height
            let rect = CGRect(origin: .zero, size: canvasSize)
            let bgPath = Path(roundedRect: rect, cornerRadius: w * 0.24, style: .continuous)

            context.fill(
                bgPath,
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.04, green: 0.07, blue: 0.14),
                        Color(red: 0.08, green: 0.13, blue: 0.24)
                    ]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: w, y: h)
                )
            )
            context.stroke(bgPath, with: .color(accent.opacity(0.45)), lineWidth: max(1, w * 0.025))

            // Outer faceted shield
            var shield = Path()
            shield.move(to: CGPoint(x: w * 0.50, y: h * 0.16))
            shield.addLine(to: CGPoint(x: w * 0.80, y: h * 0.28))
            shield.addCurve(
                to: CGPoint(x: w * 0.50, y: h * 0.85),
                control1: CGPoint(x: w * 0.80, y: h * 0.57),
                control2: CGPoint(x: w * 0.68, y: h * 0.76)
            )
            shield.addCurve(
                to: CGPoint(x: w * 0.20, y: h * 0.28),
                control1: CGPoint(x: w * 0.32, y: h * 0.76),
                control2: CGPoint(x: w * 0.20, y: h * 0.57)
            )
            shield.closeSubpath()

            context.fill(
                shield,
                with: .linearGradient(
                    Gradient(colors: [accent.opacity(0.28), accent.opacity(0.06)]),
                    startPoint: CGPoint(x: w * 0.5, y: h * 0.16),
                    endPoint: CGPoint(x: w * 0.5, y: h * 0.85)
                )
            )
            context.stroke(shield, with: .color(accent), lineWidth: max(1.5, w * 0.055))

            // Inner "A" / Aegis apex chevron
            var apex = Path()
            apex.move(to: CGPoint(x: w * 0.34, y: h * 0.63))
            apex.addLine(to: CGPoint(x: w * 0.50, y: h * 0.32))
            apex.addLine(to: CGPoint(x: w * 0.66, y: h * 0.63))
            context.stroke(
                apex,
                with: .color(.white),
                style: StrokeStyle(lineWidth: max(1.5, w * 0.06), lineCap: .round, lineJoin: .round)
            )

            // Crossbar
            var bar = Path()
            bar.move(to: CGPoint(x: w * 0.40, y: h * 0.54))
            bar.addLine(to: CGPoint(x: w * 0.60, y: h * 0.54))
            context.stroke(
                bar,
                with: .color(accent),
                style: StrokeStyle(lineWidth: max(1.2, w * 0.045), lineCap: .round)
            )
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Aegis SecOps Logo")
    }
}
