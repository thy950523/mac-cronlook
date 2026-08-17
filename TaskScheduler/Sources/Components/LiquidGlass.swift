import SwiftUI
import AppKit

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
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var cornerRadius: CGFloat = DesignToken.Radius.lg
    var interactive = false
    @State private var isHovered = false

    private var borderGradient: LinearGradient {
        let base: [Double] = colorScheme == .dark ? [0.2, 0.05] : [0.8, 0.4]
        let boost: [Double] = colorScheme == .dark ? [0.45, 0.15] : [0.95, 0.6]
        let stops = interactive && isHovered ? boost : base
        return LinearGradient(
            colors: [
                Color.white.opacity(stops[0]),
                Color.white.opacity(stops[1])
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var showsHoverShadow: Bool {
        interactive && isHovered && !reduceMotion
    }

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.ultraThinMaterial)
            }
            // Specular highlight along the top edge — the signature glass reflection
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(colorScheme == .dark ? 0.14 : 0.55), location: 0),
                                .init(color: .clear, location: 0.14)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .allowsHitTesting(false)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(borderGradient, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            // Shadow only while hovering — a zero-radius offset shadow would
            // render as a hard ghost copy behind every card.
            .shadow(
                color: showsHoverShadow
                    ? (colorScheme == .dark ? Color.black.opacity(0.25) : Color.black.opacity(0.06))
                    : .clear,
                radius: showsHoverShadow ? 14 : 0,
                x: 0,
                y: 6
            )
            .onHover { hovering in
                guard interactive else { return }
                withAnimation(DesignToken.Motion.hover) {
                    isHovered = hovering
                }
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

    func liquidGlassCard(cornerRadius: CGFloat = DesignToken.Radius.lg, interactive: Bool = false) -> some View {
        modifier(LiquidGlassCard(cornerRadius: cornerRadius, interactive: interactive))
    }

    func liquidGlassPanel(cornerRadius: CGFloat = DesignToken.Radius.xl) -> some View {
        modifier(LiquidGlassPanel(cornerRadius: cornerRadius))
    }

    func liquidGlassNavigationBar(height: CGFloat = 52) -> some View {
        modifier(LiquidGlassNavigationBar(height: height))
    }
}

// MARK: - Interaction Primitives

/// Spring scale on press — the standard tactile feedback for all buttons.
struct PressableButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .animation(DesignToken.Motion.press, value: configuration.isPressed)
    }
}

/// Shows the pointing-hand cursor over clickable non-button surfaces (cards, rows).
struct HandCursor: ViewModifier {
    func body(content: Content) -> some View {
        content.onHover { hovering in
            if hovering {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
        }
    }
}

extension View {
    func handCursor() -> some View {
        modifier(HandCursor())
    }
}

// MARK: - Theme Toggle Button

struct ThemeToggleButton: View {
    @Binding var isDarkMode: Bool
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        Button {
            withAnimation(DesignToken.Motion.selection) {
                isDarkMode.toggle()
            }
        } label: {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 36, height: 36)

                Group {
                    if isDarkMode {
                        Image(systemName: "sun.max.fill")
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color(hex: "FFD60A"), Color(hex: "FF9F0A")],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    } else {
                        Image(systemName: "moon.fill")
                            .foregroundStyle(DesignToken.Colors.brandGradient)
                    }
                }
                .font(.system(size: 15, weight: .medium))
                .scaleEffect(isHovered && !reduceMotion ? 1.12 : 1)
                .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
            .overlay {
                Circle()
                    .stroke(
                        isHovered
                            ? Color.white.opacity(isDarkMode ? 0.45 : 0.9)
                            : Color.white.opacity(isDarkMode ? 0.2 : 0.6),
                        lineWidth: 0.5
                    )
            }
            .animation(DesignToken.Motion.hover, value: isHovered)
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.9))
        .onHover { hovering in
            isHovered = hovering
        }
        .help(isDarkMode ? "切换到浅色模式" : "切换到深色模式")
        .accessibilityLabel(isDarkMode ? "切换到浅色模式" : "切换到深色模式")
    }
}
