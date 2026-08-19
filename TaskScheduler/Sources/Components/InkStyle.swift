import SwiftUI
import AppKit

// MARK: - 墨线样式原语
//
// 这套界面的全部"质感"来自三件事：2px 墨色硬边框、小圆角、
// 100% 不透明的硬位移阴影。禁止任何 radius > 0 的模糊阴影。

// MARK: - 纸片卡片

/// 标准卡片：纸面底 + 2px 墨色边框 + 8pt 圆角。
/// `lift` > 0 时给**背景色块**附加硬位移阴影（只有形状投影，
/// 文字与图标不参与，避免 CSS box-shadow 在 SwiftUI 里的"文字重影"）。
struct InkCard: ViewModifier {
    var cornerRadius: CGFloat = DesignToken.Radius.md
    var fill: Color = DesignToken.Colors.paper
    var lift: CGFloat = 0
    var lineWidth: CGFloat = DesignToken.Line.border

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(fill)
                    .shadow(color: DesignToken.Colors.inkShadow, radius: 0, x: lift, y: lift)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(DesignToken.Colors.line, lineWidth: lineWidth)
            )
    }
}

extension View {
    func inkCard(
        cornerRadius: CGFloat = DesignToken.Radius.md,
        fill: Color = DesignToken.Colors.paper,
        lift: CGFloat = 0,
        lineWidth: CGFloat = DesignToken.Line.border
    ) -> some View {
        modifier(InkCard(cornerRadius: cornerRadius, fill: fill, lift: lift, lineWidth: lineWidth))
    }
}

// MARK: - 按压物理

/// 主按钮按压：色块静止时悬在 2px 硬阴影上，按下时阴影归零、
/// 整体向右下位移 2px —— 纸片被按进桌面的物理感。
/// 背景与阴影由样式统一绘制（阴影只属于色块，不重影文字）。
struct InkPressButtonStyle: ButtonStyle {
    var fill: Color = DesignToken.Colors.blue
    var lift: CGFloat = DesignToken.HardShadow.press
    var cornerRadius: CGFloat = DesignToken.Radius.sm

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, DesignToken.Spacing.space4)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(fill)
                    .shadow(
                        color: DesignToken.Colors.inkShadow,
                        radius: 0,
                        x: configuration.isPressed ? 0 : lift,
                        y: configuration.isPressed ? 0 : lift
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.border)
            )
            .offset(
                x: configuration.isPressed ? lift : 0,
                y: configuration.isPressed ? lift : 0
            )
            .animation(DesignToken.Motion.press, value: configuration.isPressed)
    }
}

/// 无阴影件（图标按钮、列表项）的轻按压：仅位移 1px。
struct InkFlatButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(
                x: configuration.isPressed ? 1 : 0,
                y: configuration.isPressed ? 1 : 0
            )
            .animation(DesignToken.Motion.press, value: configuration.isPressed)
    }
}

// MARK: - 指针

/// 可点击的非按钮表面（卡片、行）显示手型光标。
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

// MARK: - 墨线开关

/// 手绘开关：墨框轨道 + 白色描边旋钮，开启时轨道填品牌蓝。
struct InkToggle: View {
    @Binding var isOn: Bool
    var width: CGFloat = 40
    var height: CGFloat = 22

    var body: some View {
        Button {
            withAnimation(DesignToken.Motion.press) {
                isOn.toggle()
            }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                    .fill(isOn ? DesignToken.Colors.blue : DesignToken.Colors.paper)
                    .overlay(
                        RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                            .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin)
                    )

                Circle()
                    .fill(DesignToken.Colors.paperBright)
                    .overlay(
                        Circle()
                            .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin)
                    )
                    .frame(width: height - 6, height: height - 6)
                    .padding(3)
            }
            .frame(width: width, height: height)
        }
        .buttonStyle(InkFlatButtonStyle())
        .accessibilityLabel(isOn ? "已开启" : "已关闭")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - 状态指示点

/// 状态指示灯：等待 = 空心墨圈，其余 = 实心状态色 + 墨圈。
/// 运行中带一圈呼吸描边，一眼区分"在跑"和"跑完"。
struct StatusDot: View {
    let color: Color
    var filled: Bool = true
    var pulsing: Bool = false
    var size: CGFloat = 10
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        ZStack {
            if pulsing && !reduceMotion {
                Circle()
                    .stroke(color.opacity(breathe ? 0 : 0.7), lineWidth: 1.5)
                    .scaleEffect(breathe ? 1.9 : 1)
                    .opacity(breathe ? 0 : 1)
            }

            Circle()
                .fill(filled ? color : DesignToken.Colors.paper)
                .frame(width: size, height: size)
                .overlay(
                    Circle()
                        .stroke(DesignToken.Colors.line, lineWidth: 1.2)
                        .frame(width: size, height: size)
                )
        }
        .frame(width: size, height: size)
        .onAppear {
            guard pulsing && !reduceMotion else { return }
            withAnimation(.easeOut(duration: 1.4).repeatForever(autoreverses: false)) {
                breathe = true
            }
        }
    }
}

/// 呼吸状态点 — 侧边栏 MCP 在线指示等常驻信号。
struct PulsingStatusDot: View {
    let color: Color
    @State private var pulsing = false
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(pulsing ? 0 : 0.6), lineWidth: 1.6)
                .scaleEffect(pulsing ? 2 : 1)
                .opacity(pulsing ? 0 : 1)

            Circle()
                .fill(color)
                .frame(width: 9, height: 9)
                .overlay(
                    Circle()
                        .stroke(DesignToken.Colors.line, lineWidth: 1.2)
                        .frame(width: 9, height: 9)
                )
        }
        .frame(width: 9, height: 9)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) {
                pulsing = true
            }
        }
    }
}
