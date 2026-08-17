import SwiftUI
import Foundation

// MARK: - Theme Manager

@Observable
class ThemeManager: ObservableObject {
    var colorScheme: ColorScheme? = nil
    var isDarkMode: Bool = true {
        didSet {
            colorScheme = isDarkMode ? .dark : .light
        }
    }

    func toggle() {
        isDarkMode.toggle()
    }
}

// MARK: - Design Tokens

enum DesignToken {
    // MARK: Colors - Light Theme
    enum Light {
        static let background = Color.white
        static let surfacePrimary = Color.white
        static let surfaceSecondary = Color(hex: "F5F5F7")
        static let surfaceElevated = Color.white

        static let border = Color(hex: "D1D1D6")
        static let borderSubtle = Color(hex: "E5E5EA")

        static let textPrimary = Color(hex: "1D1D1F")
        static let textSecondary = Color(hex: "48484A")
        static let textTertiary = Color(hex: "AEAEB2")

        static let accent = Color(hex: "0071E3")
        static let accentLight = Color(hex: "007AFF")
        static let accentDim = Color(hex: "0071E3").opacity(0.12)

        static let glassTint = Color.white.opacity(0.90)
        static let glassBorder = Color.white.opacity(0.5)
    }

    // MARK: Colors - Dark Theme
    enum Dark {
        static let background = Color(hex: "1C1C1E")
        static let surfacePrimary = Color(hex: "2C2C2E")
        static let surfaceSecondary = Color(hex: "3A3A3C")
        static let surfaceElevated = Color(hex: "48484A")

        static let border = Color(hex: "545458")
        static let borderSubtle = Color(hex: "38383A")

        static let textPrimary = Color.white
        static let textSecondary = Color(hex: "ABABAB")
        static let textTertiary = Color(hex: "636366")

        static let accent = Color(hex: "0A84FF")
        static let accentLight = Color(hex: "40A9FF")
        static let accentDim = Color(hex: "0A84FF").opacity(0.15)

        static let glassTint = Color.white.opacity(0.08)
        static let glassBorder = Color.white.opacity(0.18)
    }

    // MARK: Status Colors (shared across themes)
    enum Colors {
        static let statusSuccess = Color(hex: "34C759")
        static let statusFailed = Color(hex: "FF453A")
        static let statusRunning = Color(hex: "0A84FF")
        static let statusWarning = Color(hex: "FF9F0A")
        static let statusPending = Color(hex: "8E8E93")
        static let statusDisabled = Color(hex: "48484A")

        static let typeScript = Color(hex: "98989D")
        static let typePython = Color(hex: "3776AB")
        static let typeHTTP = Color(hex: "30D158")

        static let brandGradient = LinearGradient(
            colors: [Color(hex: "0A84FF"), Color(hex: "5E5CE6")],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // MARK: Spacing
    enum Spacing {
        static let space1: CGFloat = 4
        static let space2: CGFloat = 8
        static let space3: CGFloat = 12
        static let space4: CGFloat = 16
        static let space5: CGFloat = 20
        static let space6: CGFloat = 24
        static let space8: CGFloat = 32
        static let space10: CGFloat = 40
        static let space12: CGFloat = 48
    }

    // MARK: Radius
    enum Radius {
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 20
    }

    // MARK: Motion
    enum Motion {
        static let hover = Animation.easeInOut(duration: 0.15)
        static let press = Animation.spring(response: 0.3, dampingFraction: 0.6)
        static let selection = Animation.spring(response: 0.35, dampingFraction: 0.8)
        static let expand = Animation.spring(response: 0.4, dampingFraction: 0.85)
    }

    // MARK: Typography
    enum Typography {
        static let fontCode = "SF Mono"

        static func uiFont(size: CGFloat, weight: Font.Weight = .regular) -> Font {
            .system(size: size, weight: weight, design: .default)
        }

        static func codeFont(size: CGFloat = 13) -> Font {
            .system(size: size, design: .monospaced)
        }
    }
}

// MARK: - Theme-aware Color Environment

struct ThemeColors {
    let background: Color
    let surfacePrimary: Color
    let surfaceSecondary: Color
    let surfaceElevated: Color
    let border: Color
    let borderSubtle: Color
    let textPrimary: Color
    let textSecondary: Color
    let textTertiary: Color
    let accent: Color
    let accentLight: Color
    let accentDim: Color
    let glassTint: Color
    let glassBorder: Color

    static let light = ThemeColors(
        background: DesignToken.Light.background,
        surfacePrimary: DesignToken.Light.surfacePrimary,
        surfaceSecondary: DesignToken.Light.surfaceSecondary,
        surfaceElevated: DesignToken.Light.surfaceElevated,
        border: DesignToken.Light.border,
        borderSubtle: DesignToken.Light.borderSubtle,
        textPrimary: DesignToken.Light.textPrimary,
        textSecondary: DesignToken.Light.textSecondary,
        textTertiary: DesignToken.Light.textTertiary,
        accent: DesignToken.Light.accent,
        accentLight: DesignToken.Light.accentLight,
        accentDim: DesignToken.Light.accentDim,
        glassTint: DesignToken.Light.glassTint,
        glassBorder: DesignToken.Light.glassBorder
    )

    static let dark = ThemeColors(
        background: DesignToken.Dark.background,
        surfacePrimary: DesignToken.Dark.surfacePrimary,
        surfaceSecondary: DesignToken.Dark.surfaceSecondary,
        surfaceElevated: DesignToken.Dark.surfaceElevated,
        border: DesignToken.Dark.border,
        borderSubtle: DesignToken.Dark.borderSubtle,
        textPrimary: DesignToken.Dark.textPrimary,
        textSecondary: DesignToken.Dark.textSecondary,
        textTertiary: DesignToken.Dark.textTertiary,
        accent: DesignToken.Dark.accent,
        accentLight: DesignToken.Dark.accentLight,
        accentDim: DesignToken.Dark.accentDim,
        glassTint: DesignToken.Dark.glassTint,
        glassBorder: DesignToken.Dark.glassBorder
    )
}

// MARK: - Theme Environment Key

private struct ThemeColorsKey: EnvironmentKey {
    static let defaultValue: ThemeColors = .dark
}

extension EnvironmentValues {
    var themeColors: ThemeColors {
        get { self[ThemeColorsKey.self] }
        set { self[ThemeColorsKey.self] = newValue }
    }
}

// MARK: - Color Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
