import SwiftUI
import AppKit

// MARK: - Shared Components（墨线体系）

/// 页面标题行 — 纸面 + 2px 墨色底线 + 蓝色贴纸图标章，像手账本的一级标题。
struct PageHeader<Trailing: View>: View {
    let title: String
    let icon: SketchIcon.Name?
    @ViewBuilder let trailing: () -> Trailing

    init(
        _ title: String,
        icon: SketchIcon.Name? = nil,
        @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }
    ) {
        self.title = title
        self.icon = icon
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: DesignToken.Spacing.space4) {
            if let icon = icon {
                SketchIcon(icon, size: 18)
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                            .fill(DesignToken.Colors.blue)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                            .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin)
                    )
            }

            Text(title)
                .font(DesignToken.Typography.uiFont(size: 24, weight: .bold))
                .foregroundColor(DesignToken.Colors.ink)

            Spacer(minLength: DesignToken.Spacing.space4)

            trailing()
        }
        .padding(.horizontal, DesignToken.Spacing.space6)
        .padding(.vertical, DesignToken.Spacing.space4)
        .frame(maxWidth: .infinity)
        .background(DesignToken.Colors.paper)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(DesignToken.Colors.line)
                .frame(height: DesignToken.Line.border)
        }
    }
}

// MARK: - 徽章

/// 状态徽章：粉彩底 + 墨框 + 指示点（等待 = 空心圈，其余 = 实心）。
struct StatusBadge: View {
    let status: ExecutionStatus
    var compact: Bool = false

    init(_ status: ExecutionStatus, compact: Bool = false) {
        self.status = status
        self.compact = compact
    }

    var body: some View {
        HStack(spacing: 5) {
            StatusDot(
                color: status.color,
                filled: status != .pending,
                pulsing: status == .running,
                size: 8
            )

            if !compact {
                Text(status.displayName)
                    .font(DesignToken.Typography.uiFont(size: 11, weight: .medium))
                    .foregroundColor(DesignToken.Colors.ink)
            }
        }
        .padding(.horizontal, compact ? 6 : 9)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .fill(status.color)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin)
        )
    }
}

/// 任务类型徽章 — 纸面 + 墨框 + 手绘图标。
struct TypeBadge: View {
    let type: TaskType

    var body: some View {
        HStack(spacing: 4) {
            SketchIcon(type.sketchIcon, size: 14, weight: 1.3)
            Text(type.displayName)
                .font(DesignToken.Typography.uiFont(size: 11, weight: .medium))
        }
        .foregroundColor(DesignToken.Colors.ink)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .fill(DesignToken.Colors.paper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin)
        )
    }
}

/// 触发方式徽章 — Cron 表达式用等宽字，像盖在纸面上的铅字。
struct TriggerBadge: View {
    let trigger: TriggerType
    let cronExpression: String?

    var body: some View {
        HStack(spacing: 4) {
            SketchIcon(trigger.sketchIcon, size: 14, weight: 1.3)
            if trigger == .cron, let expr = cronExpression {
                Text(expr)
                    .font(DesignToken.Typography.codeFont(size: 11))
            } else {
                Text(trigger.displayName)
                    .font(DesignToken.Typography.uiFont(size: 11, weight: .medium))
            }
        }
        .foregroundColor(DesignToken.Colors.ink)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .fill(DesignToken.Colors.paper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin)
        )
    }
}

// MARK: - 统计卡

/// 数字统计卡 — 浮起的纸片：墨框 + 3px 硬阴影 + 左上状态色方点。
struct StatCard: View {
    let title: String
    let value: String
    let subtitle: String?
    let color: Color

    init(
        _ title: String,
        value: String,
        subtitle: String? = nil,
        color: Color = DesignToken.Colors.blue
    ) {
        self.title = title
        self.value = value
        self.subtitle = subtitle
        self.color = color
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
            HStack(spacing: DesignToken.Spacing.space2) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(color)
                    .frame(width: 10, height: 10)
                    .overlay(
                        RoundedRectangle(cornerRadius: 2)
                            .stroke(DesignToken.Colors.line, lineWidth: 1.2)
                    )

                Text(title)
                    .font(DesignToken.Typography.uiFont(size: 12))
                    .foregroundColor(DesignToken.Colors.inkSoft)
            }

            Text(value)
                .font(DesignToken.Typography.uiFont(size: 26, weight: .bold))
                .foregroundColor(DesignToken.Colors.ink)

            if let subtitle = subtitle {
                Text(subtitle)
                    .font(DesignToken.Typography.uiFont(size: 12))
                    .foregroundColor(DesignToken.Colors.inkFaint)
            }
        }
        .padding(DesignToken.Spacing.space4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .inkCard(lift: DesignToken.HardShadow.float)
    }
}

// MARK: - 代码块

/// 代码/日志块 — 纸面 + 墨框，不用深色底；等宽墨字直接写在纸上。
struct CodeBlock: View {
    let code: String
    let language: String?
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                if let language = language {
                    Text(language)
                        .font(DesignToken.Typography.codeFont(size: 11))
                        .foregroundColor(DesignToken.Colors.inkFaint)
                }
                Spacer()
                copyButton
            }
            .padding(.horizontal, DesignToken.Spacing.space3)
            .padding(.vertical, DesignToken.Spacing.space2)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(DesignToken.Colors.divider)
                    .frame(height: 1)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(DesignToken.Typography.codeFont())
                    .foregroundColor(DesignToken.Colors.ink)
                    .padding(DesignToken.Spacing.space3)
            }
            .frame(maxHeight: 220)
        }
        .background(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .fill(DesignToken.Colors.paper)
        )
        .clipShape(RoundedRectangle(cornerRadius: DesignToken.Radius.sm))
        .overlay(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.border)
        )
    }

    private var copyButton: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(code, forType: .string)
            withAnimation(DesignToken.Motion.hover) { copied = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation(DesignToken.Motion.hover) { copied = false }
            }
        } label: {
            HStack(spacing: 4) {
                SketchIcon(copied ? .check : .copy, size: 14, weight: 1.3)
                Text(copied ? "已复制" : "复制")
                    .font(DesignToken.Typography.uiFont(size: 11, weight: .medium))
            }
            .foregroundColor(DesignToken.Colors.ink)
            .padding(.horizontal, DesignToken.Spacing.space2)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                    .fill(copied ? DesignToken.Colors.green : DesignToken.Colors.paper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                    .stroke(DesignToken.Colors.line, lineWidth: 1.2)
            )
        }
        .buttonStyle(InkFlatButtonStyle())
        .help("复制代码")
    }
}

// MARK: - 任务卡片

/// 任务卡片 — CronRelay 的核心元素：
/// 左侧状态指示点（空心 = 停用，实心绿 = 启用），
/// 纸片悬浮感来自 3px 硬阴影，悬停整卡染上悬浮蓝。
struct TaskCard: View {
    let task: TaskModel
    let onRun: () -> Void
    let onToggle: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onSelect: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: DesignToken.Spacing.space3) {
            StatusDot(
                color: DesignToken.Colors.green,
                filled: task.enabled,
                size: 11
            )

            VStack(alignment: .leading, spacing: 4) {
                Text(task.name)
                    .font(DesignToken.Typography.uiFont(size: 15, weight: .medium))
                    .foregroundColor(task.enabled ? DesignToken.Colors.ink : DesignToken.Colors.inkFaint)
                    .lineLimit(1)

                HStack(spacing: DesignToken.Spacing.space2) {
                    if task.trigger == .cron, let expr = task.cronExpression {
                        Text(expr)
                            .font(DesignToken.Typography.codeFont(size: 12))
                            .foregroundColor(DesignToken.Colors.inkSoft)
                    }
                    Text(task.enabled ? "已启用" : "已停用")
                        .font(DesignToken.Typography.uiFont(size: 12))
                        .foregroundColor(task.enabled ? DesignToken.Colors.inkSoft : DesignToken.Colors.inkFaint)
                }
            }

            Spacer()

            // 徽章与操作按钮同位叠放交叉淡入，避免悬停时右侧宽度跳动
            ZStack {
                HStack(spacing: DesignToken.Spacing.space2) {
                    TypeBadge(type: task.type)
                    TriggerBadge(trigger: task.trigger, cronExpression: task.cronExpression)
                }
                .opacity(isHovered ? 0 : 1)

                HStack(spacing: DesignToken.Spacing.space1) {
                    IconActionButton(.bolt, tooltip: "立即执行") {
                        onRun()
                    }
                    IconActionButton(task.enabled ? .pause : .play, tooltip: task.enabled ? "停用" : "启用") {
                        onToggle()
                    }
                    IconActionButton(.pencil, tooltip: "编辑") {
                        onEdit()
                    }
                    IconActionButton(.trash, tint: DesignToken.Colors.rust, tooltip: "删除") {
                        onDelete()
                    }
                }
                .opacity(isHovered ? 1 : 0)
                .allowsHitTesting(isHovered)
            }
        }
        .padding(.horizontal, DesignToken.Spacing.space4)
        .padding(.vertical, DesignToken.Spacing.space4)
        .background(
            RoundedRectangle(cornerRadius: DesignToken.Radius.md)
                .fill(isHovered ? DesignToken.Colors.blueHover : DesignToken.Colors.paper)
                .shadow(color: DesignToken.Colors.inkShadow, radius: 0, x: DesignToken.HardShadow.float, y: DesignToken.HardShadow.float)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DesignToken.Radius.md)
                .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.border)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect()
        }
        .onHover { hovering in
            withAnimation(DesignToken.Motion.hover) {
                isHovered = hovering
            }
        }
        .handCursor()
    }
}

// MARK: - 按钮

/// 主按钮 — 品牌蓝纸片：墨框 + 2px 硬阴影，按下时按进阴影。
struct PrimaryButton: View {
    let title: String
    let icon: SketchIcon.Name?
    let action: () -> Void
    var disabled: Bool = false

    init(
        _ title: String,
        icon: SketchIcon.Name? = nil,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.disabled = disabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: DesignToken.Spacing.space2) {
                if let icon = icon {
                    SketchIcon(icon, size: 18)
                }
                Text(title)
                    .font(DesignToken.Typography.uiFont(size: 14, weight: .medium))
            }
            .foregroundColor(DesignToken.Colors.ink)
        }
        .buttonStyle(InkPressButtonStyle(fill: DesignToken.Colors.blue, lift: disabled ? 0 : DesignToken.HardShadow.press))
        .opacity(disabled ? 0.45 : 1)
        .disabled(disabled)
    }
}

enum SecondaryButtonTone {
    case normal
    case destructive
}

/// 次级按钮 — 纸面纸片；破坏性操作换铁锈红底。
struct SecondaryButton: View {
    let title: String
    let icon: SketchIcon.Name?
    let tone: SecondaryButtonTone
    let action: () -> Void
    @State private var isHovered = false

    init(
        _ title: String,
        icon: SketchIcon.Name? = nil,
        tone: SecondaryButtonTone = .normal,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.tone = tone
        self.action = action
    }

    private var fill: Color {
        if tone == .destructive { return DesignToken.Colors.rust }
        return isHovered ? DesignToken.Colors.blueHover : DesignToken.Colors.paper
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: DesignToken.Spacing.space2) {
                if let icon = icon {
                    SketchIcon(icon, size: 18)
                }
                Text(title)
                    .font(DesignToken.Typography.uiFont(size: 14, weight: .medium))
            }
            .foregroundColor(DesignToken.Colors.ink)
        }
        .buttonStyle(InkPressButtonStyle(fill: fill))
        .onHover { hovering in
            withAnimation(DesignToken.Motion.hover) {
                isHovered = hovering
            }
        }
    }
}

/// 紧凑图标按钮 — 悬停浮出墨框蓝底小方块。
struct IconActionButton: View {
    let icon: SketchIcon.Name
    var size: CGFloat = 18
    let tint: Color
    let tooltip: String
    let action: () -> Void
    @State private var isHovered = false

    init(
        _ icon: SketchIcon.Name,
        size: CGFloat = 18,
        tint: Color = DesignToken.Colors.ink,
        tooltip: String,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.size = size
        self.tint = tint
        self.tooltip = tooltip
        self.action = action
    }

    var body: some View {
        Button {
            action()
        } label: {
            SketchIcon(icon, size: size, color: tint)
                .frame(width: 30, height: 30)
                .background(
                    RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                        .fill(isHovered ? DesignToken.Colors.blueHover : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                        .stroke(isHovered ? DesignToken.Colors.ink : Color.clear, lineWidth: DesignToken.Line.borderThin)
                )
        }
        .buttonStyle(InkFlatButtonStyle())
        .onHover { hovering in
            withAnimation(DesignToken.Motion.hover) {
                isHovered = hovering
            }
        }
        .help(tooltip)
        .accessibilityLabel(tooltip)
    }
}

// MARK: - 搜索框

/// 墨框搜索框 — 聚焦时整框染悬浮蓝，像被马克笔高亮。
struct SearchField: View {
    @Binding var text: String
    let placeholder: String
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: DesignToken.Spacing.space2) {
            SketchIcon(.search, size: 16, color: DesignToken.Colors.inkSoft)

            TextField(placeholder, text: $text)
                .font(DesignToken.Typography.uiFont(size: 14))
                .foregroundColor(DesignToken.Colors.ink)
                .textFieldStyle(.plain)
                .focused($isFocused)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    SketchIcon(.xmark, size: 14, weight: 1.3, color: DesignToken.Colors.inkFaint)
                }
                .buttonStyle(InkFlatButtonStyle())
                .help("清空搜索")
            }
        }
        .padding(.horizontal, DesignToken.Spacing.space3)
        .padding(.vertical, DesignToken.Spacing.space2)
        .background(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .fill(isFocused ? DesignToken.Colors.blueHover : DesignToken.Colors.paper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.border)
        )
        .animation(DesignToken.Motion.hover, value: isFocused)
    }
}

// MARK: - 区块标题

/// 区块标题 — 手绘图钉图标 + 标题 + 一段断续的"手绘虚线"补齐到行尾。
struct SectionHeader: View {
    let title: String
    let icon: SketchIcon.Name?

    init(_ title: String, icon: SketchIcon.Name? = nil) {
        self.title = title
        self.icon = icon
    }

    var body: some View {
        HStack(spacing: DesignToken.Spacing.space2) {
            if let icon = icon {
                SketchIcon(icon, size: 18)
            }
            Text(title)
                .font(DesignToken.Typography.uiFont(size: 13, weight: .bold))
                .foregroundColor(DesignToken.Colors.ink)

            SketchDash()
                .stroke(DesignToken.Colors.ink.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 7]))
                .frame(height: 2)
        }
        .padding(.bottom, DesignToken.Spacing.space2)
    }
}

/// 手绘断续线 — 随手画的补线。
struct SketchDash: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: rect.height / 2 + 0.8))
        p.addLine(to: CGPoint(x: rect.width, y: rect.height / 2))
        return p
    }
}

// MARK: - 空状态

/// 不规则"纸片 Blob" — 空状态与引导的承载底形，呼应图标中的纸片。
struct BlobShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: 0.16 * w, y: 0.5 * h))
        p.addCurve(
            to: CGPoint(x: 0.5 * w, y: 0.12 * h),
            control1: CGPoint(x: 0.13 * w, y: 0.26 * h),
            control2: CGPoint(x: 0.3 * w, y: 0.1 * h)
        )
        p.addCurve(
            to: CGPoint(x: 0.85 * w, y: 0.42 * h),
            control1: CGPoint(x: 0.74 * w, y: 0.13 * h),
            control2: CGPoint(x: 0.89 * w, y: 0.24 * h)
        )
        p.addCurve(
            to: CGPoint(x: 0.68 * w, y: 0.86 * h),
            control1: CGPoint(x: 0.9 * w, y: 0.62 * h),
            control2: CGPoint(x: 0.81 * w, y: 0.83 * h)
        )
        p.addCurve(
            to: CGPoint(x: 0.16 * w, y: 0.5 * h),
            control1: CGPoint(x: 0.42 * w, y: 0.9 * h),
            control2: CGPoint(x: 0.2 * w, y: 0.74 * h)
        )
        p.closeSubpath()
        return p
    }
}

/// 空状态 — 大号手绘图标坐在纸片 Blob 里。
struct EmptyStateView: View {
    let icon: SketchIcon.Name
    let title: String
    let description: String
    let actionTitle: String?
    let action: (() -> Void)?

    init(
        icon: SketchIcon.Name,
        title: String,
        description: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.description = description
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        VStack(spacing: DesignToken.Spacing.space5) {
            VStack(spacing: DesignToken.Spacing.space4) {
                SketchIcon(icon, size: 56, weight: 1.7)
                    .foregroundColor(DesignToken.Colors.ink)

                Text(title)
                    .font(DesignToken.Typography.uiFont(size: 17, weight: .bold))
                    .foregroundColor(DesignToken.Colors.ink)

                Text(description)
                    .font(DesignToken.Typography.uiFont(size: 13))
                    .foregroundColor(DesignToken.Colors.inkSoft)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 280)
            }
            .padding(DesignToken.Spacing.space10)
            .background(
                BlobShape()
                    .fill(DesignToken.Colors.paper)
                    .shadow(color: DesignToken.Colors.inkShadow, radius: 0, x: DesignToken.HardShadow.float, y: DesignToken.HardShadow.float)
            )
            .overlay(
                BlobShape()
                    .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.border)
            )

            if let actionTitle = actionTitle, let action = action {
                PrimaryButton(actionTitle, icon: .plus, action: action)
            }
        }
        .padding(DesignToken.Spacing.space8)
    }
}
