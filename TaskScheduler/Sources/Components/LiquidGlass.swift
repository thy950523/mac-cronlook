import SwiftUI

// MARK: - Liquid Glass Modifier

struct LiquidGlassBackground: ViewModifier {
    @Environment(\.colorScheme) var colorScheme
    var cornerRadius: CGFloat = DesignToken.Radius.lg
    var blurRadius: CGFloat = 20
    var saturation: CGFloat = 1.5

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.ultraThinMaterial)
                    .saturation(saturation)
                    .blur(radius: blurRadius * 0.3)
            }
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.regularMaterial)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(
                        colorScheme == .dark
                            ? Color.white.opacity(0.15)
                            : Color.white.opacity(0.6),
                        lineWidth: 0.5
                    )
            }
            .shadow(
                color: colorScheme == .dark
                    ? Color.black.opacity(0.3)
                    : Color.black.opacity(0.08),
                radius: 16,
                x: 0,
                y: 8
            )
            .shadow(
                color: colorScheme == .dark
                    ? Color.accentColor.opacity(0.05)
                    : Color.blue.opacity(0.05),
                radius: 4,
                x: 0,
                y: 2
            )
    }
}

struct LiquidGlassCard: ViewModifier {
    @Environment(\.colorScheme) var colorScheme
    var cornerRadius: CGFloat = DesignToken.Radius.lg

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.ultraThinMaterial)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(
                        colorScheme == .dark
                            ? LinearGradient(
                                colors: [Color.white.opacity(0.2), Color.white.opacity(0.05)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            : LinearGradient(
                                colors: [Color.white.opacity(0.8), Color.white.opacity(0.4)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                        lineWidth: 1
                    )
            }
    }
}

struct LiquidGlassPanel: ViewModifier {
    @Environment(\.colorScheme) var colorScheme
    var cornerRadius: CGFloat = DesignToken.Radius.xl

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.thickMaterial)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(
                        colorScheme == .dark
                            ? LinearGradient(
                                colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            : LinearGradient(
                                colors: [Color.white.opacity(0.9), Color.white.opacity(0.5)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                        lineWidth: 1
                    )
            }
            .shadow(
                color: colorScheme == .dark
                    ? Color.black.opacity(0.5)
                    : Color.black.opacity(0.1),
                radius: 32,
                x: 0,
                y: 20
            )
    }
}

struct LiquidGlassNavigationBar: ViewModifier {
    @Environment(\.colorScheme) var colorScheme
    var height: CGFloat = 52

    func body(content: Content) -> some View {
        content
            .frame(height: height)
            .background {
                Rectangle()
                    .fill(.ultraThinMaterial)
            }
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(
                        colorScheme == .dark
                            ? Color.white.opacity(0.08)
                            : Color.black.opacity(0.06)
                    )
                    .frame(height: 0.5)
            }
    }
}

extension View {
    func liquidGlass(
        cornerRadius: CGFloat = DesignToken.Radius.lg,
        blurRadius: CGFloat = 20
    ) -> some View {
        modifier(LiquidGlassBackground(cornerRadius: cornerRadius, blurRadius: blurRadius))
    }

    func liquidGlassCard(cornerRadius: CGFloat = DesignToken.Radius.lg) -> some View {
        modifier(LiquidGlassCard(cornerRadius: cornerRadius))
    }

    func liquidGlassPanel(cornerRadius: CGFloat = DesignToken.Radius.xl) -> some View {
        modifier(LiquidGlassPanel(cornerRadius: cornerRadius))
    }

    func liquidGlassNavigationBar(height: CGFloat = 52) -> some View {
        modifier(LiquidGlassNavigationBar(height: height))
    }
}

// MARK: - Theme Toggle Button

struct ThemeToggleButton: View {
    @Binding var isDarkMode: Bool
    @State private var isAnimating = false

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                isDarkMode.toggle()
            }
        } label: {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 36, height: 36)

                Image(systemName: isDarkMode ? "sun.max.fill" : "moon.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(
                        isDarkMode
                            ? .linearGradient(
                                colors: [Color(hex: "FFD60A"), Color(hex: "FF9F0A")],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            : .linearGradient(
                                colors: [Color(hex: "5E5CE6"), Color(hex: "0A84FF")],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                    )
                    .rotationEffect(.degrees(isAnimating ? 360 : 0))
            }
            .overlay {
                Circle()
                    .stroke(
                        isDarkMode
                            ? Color.white.opacity(0.2)
                            : Color.white.opacity(0.6),
                        lineWidth: 0.5
                    )
            }
        }
        .buttonStyle(.plain)
    }
}
