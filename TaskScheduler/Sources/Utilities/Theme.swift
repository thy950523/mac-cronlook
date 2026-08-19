import SwiftUI
import Foundation

// MARK: - Design Tokens — CronRelay 墨线手绘设计系统
//
// 视觉原则（与 App 图标同源）：
// · 大色块 + 高对比度墨色线稿，界面底色为象牙白"纸面"。
// · 禁用渐变与透明度色块；唯一的"阴影"是 100% 不透明的硬位移阴影。
// · 圆角统一 6 / 8pt，模拟马克笔圆头的钝感。
// · 状态色：绿（马克笔绿，加深可作线条色）= 成功/运行，锈红 = 失败/错误，芥末黄 = 等待/暂停。

// MARK: - Design Tokens

enum DesignToken {
    // MARK: Colors
    enum Colors {
        /// 纸面象牙白 — 窗口底色、卡片、输入框
        static let paper = Color(hex: "FAF9F5")
        /// 纯白 — 侧边栏选中"纸片"与需要从纸面上跳出的内衬
        static let paperBright = Color.white
        /// 墨黑 — 标题、正文，界面的骨架（仅用于文字，保持高对比）
        static let ink = Color(hex: "141413")
        /// 描线墨 — 边框/分割线/图标线条；比纯墨柔一档，纯黑边框过于突兀
        static let line = Color(hex: "141413").opacity(0.8)
        /// 硬阴影墨 — 灰阶化：保留纸片层次，但不再漆黑
        static let inkShadow = Color(hex: "141413").opacity(0.55)
        /// 暖灰 — 次级文字（实色，不用透明度）
        static let inkSoft = Color(hex: "57554F")
        /// 浅暖灰 — 三级/辅助文字（对比度 ≥4.5:1 于纸面）
        static let inkFaint = Color(hex: "6F6D66")

        /// 品牌浅蓝 — 侧边栏底色、主按钮、选中态（降饱和版本，更沉稳）
        static let blue = Color(hex: "B3D1EC")
        /// 悬浮蓝 — 列表悬停、次级按钮按下
        static let blueHover = Color(hex: "C5E3F5")
        /// 极浅蓝晕染 — 展开详情、次级信息区的底色（实色，不用透明度）
        static let blueWash = Color(hex: "EAF1F8")

        /// 马克笔绿 — 成功 / 运行中（加深版：纸面线条对比度约 3.8:1，与锈红同量级）
        static let green = Color(hex: "3E8E5A")
        /// 铁锈红 — 失败 / 错误
        static let rust = Color(hex: "D97871")
        /// 柔和芥末黄 — 等待 / 暂停 / 重试
        static let yellow = Color(hex: "F3D78A")

        /// 轻量分割线 — 墨色 15%，避免满屏黑线
        static let divider = Color(hex: "141413").opacity(0.15)

        // 状态语义别名（模型层与视图层共用一套口径）
        static let statusSuccess = green
        static let statusRunning = green
        static let statusFailed = rust
        static let statusTimeout = rust
        static let statusWarning = yellow
        static let statusPending = yellow
        static let statusDisabled = inkFaint
    }

    // MARK: Line Widths
    enum Line {
        /// 核心组件硬边框：2px
        static let border: CGFloat = 2
        /// 徽章等小件的边框（1.5 显得涂鸦感重，压细到 1.2）
        static let borderThin: CGFloat = 1.2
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

    // MARK: Radius — 小圆角，马克笔圆头的钝感
    enum Radius {
        static let sm: CGFloat = 6
        static let md: CGFloat = 8
    }

    // MARK: Hard Shadow — 100% 不透明硬位移阴影的唯一出处
    enum HardShadow {
        /// 主按钮 2px
        static let press: CGFloat = 2
        /// 悬浮卡片 3px
        static let float: CGFloat = 3
    }

    // MARK: Motion
    enum Motion {
        static let hover = Animation.easeInOut(duration: 0.15)
        static let press = Animation.spring(response: 0.28, dampingFraction: 0.7)
        static let selection = Animation.spring(response: 0.35, dampingFraction: 0.8)
        static let expand = Animation.spring(response: 0.4, dampingFraction: 0.85)
    }

    // MARK: Typography — SF Pro 界面 / SF Mono 数据
    enum Typography {
        /// 全局字号缩放：整体放大 10%（用户要求"字体稍微调大"，改这一个系数即可整体微调）
        static let scale: CGFloat = 1.1

        static func uiFont(size: CGFloat, weight: Font.Weight = .regular) -> Font {
            .system(size: size * scale, weight: weight, design: .default)
        }

        static func codeFont(size: CGFloat = 13) -> Font {
            .system(size: size * scale, design: .monospaced)
        }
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
