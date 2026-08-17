import SwiftUI

// MARK: - Shared Components

/// Floating glass page header — the unified top bar for every page.
/// Inset from the window edges with its own rounded material backdrop.
struct PageHeader<Trailing: View>: View {
    let title: String
    @Bindable var themeManager: ThemeManager
    @ViewBuilder let trailing: () -> Trailing
    @Environment(\.themeColors) var theme

    init(
        _ title: String,
        themeManager: ThemeManager,
        @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }
    ) {
        self.title = title
        self.themeManager = themeManager
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: DesignToken.Spacing.space4) {
            Text(title)
                .font(DesignToken.Typography.uiFont(size: 24, weight: .bold))
                .foregroundColor(theme.textPrimary)

            Spacer(minLength: DesignToken.Spacing.space4)

            ThemeToggleButton(isDarkMode: $themeManager.isDarkMode)

            trailing()
        }
        .padding(.horizontal, DesignToken.Spacing.space5)
        .padding(.vertical, DesignToken.Spacing.space3)
        .frame(maxWidth: .infinity)
        .liquidGlassCard(cornerRadius: DesignToken.Radius.xl)
    }
}

struct StatusBadge: View {
    let status: ExecutionStatus
    let compact: Bool

    init(_ status: ExecutionStatus, compact: Bool = false) {
        self.status = status
        self.compact = compact
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: status.icon)
                .font(.system(size: compact ? 10 : 12, weight: .semibold))
            if !compact {
                Text(status.displayName)
                    .font(DesignToken.Typography.uiFont(size: 11, weight: .semibold))
            }
        }
        .foregroundColor(status.color)
        .padding(.horizontal, compact ? 6 : 8)
        .padding(.vertical, 3)
        .background(status.color.opacity(0.15))
        .clipShape(Capsule())
    }
}

struct TypeBadge: View {
    let type: TaskType

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: type.icon)
                .font(.system(size: 10, weight: .semibold))
            Text(type.displayName)
                .font(DesignToken.Typography.uiFont(size: 11, weight: .semibold))
        }
        .foregroundColor(type.color)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(type.color.opacity(0.15))
        .clipShape(Capsule())
    }
}

struct TriggerBadge: View {
    let trigger: TriggerType
    let cronExpression: String?
    @Environment(\.themeColors) var theme

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: trigger.icon)
                .font(.system(size: 10, weight: .semibold))
            if trigger == .cron, let expr = cronExpression {
                Text(expr)
                    .font(DesignToken.Typography.codeFont(size: 10))
            } else {
                Text(trigger.displayName)
                    .font(DesignToken.Typography.uiFont(size: 11, weight: .semibold))
            }
        }
        .foregroundColor(theme.textSecondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(theme.surfaceSecondary)
        .clipShape(Capsule())
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let subtitle: String?
    let color: Color
    @Environment(\.themeColors) var theme

    init(_ title: String, value: String, subtitle: String? = nil, color: Color = DesignToken.Colors.statusRunning) {
        self.title = title
        self.value = value
        self.subtitle = subtitle
        self.color = color
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
            HStack(spacing: DesignToken.Spacing.space2) {
                Rectangle()
                    .fill(color)
                    .frame(width: 3, height: 20)
                    .clipShape(RoundedRectangle(cornerRadius: 2))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(DesignToken.Typography.uiFont(size: 12, weight: .regular))
                        .foregroundColor(theme.textSecondary)

                    Text(value)
                        .font(DesignToken.Typography.uiFont(size: 28, weight: .bold))
                        .foregroundColor(theme.textPrimary)

                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(DesignToken.Typography.uiFont(size: 12, weight: .regular))
                            .foregroundColor(color)
                    }
                }
            }
        }
        .padding(DesignToken.Spacing.space4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard()
    }
}

struct CodeBlock: View {
    let code: String
    let language: String?
    @State private var copied = false
    @Environment(\.themeColors) var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                if let language = language {
                    Text(language)
                        .font(DesignToken.Typography.uiFont(size: 11, weight: .medium))
                        .foregroundColor(theme.textTertiary)
                }
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(code, forType: .string)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copied = false
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11))
                        Text(copied ? "已复制" : "复制")
                            .font(DesignToken.Typography.uiFont(size: 11))
                    }
                    .foregroundColor(copied ? DesignToken.Colors.statusSuccess : theme.textSecondary)
                    .padding(.horizontal, DesignToken.Spacing.space2)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                            .fill(copied ? DesignToken.Colors.statusSuccess.opacity(0.12) : Color.white.opacity(0.08))
                    )
                }
                .buttonStyle(PressableButtonStyle(pressedScale: 0.92))
                .help("复制代码")
            }
            .padding(.horizontal, DesignToken.Spacing.space3)
            .padding(.vertical, DesignToken.Spacing.space2)
            .background(Color.black.opacity(0.3))

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(DesignToken.Typography.codeFont())
                    .foregroundColor(theme.textPrimary)
                    .padding(DesignToken.Spacing.space3)
            }
            .frame(maxHeight: 200)
            .background(Color.black.opacity(0.2))
        }
        .clipShape(RoundedRectangle(cornerRadius: DesignToken.Radius.sm))
        .overlay(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .stroke(theme.borderSubtle, lineWidth: 1)
        )
    }
}

struct TaskCard: View {
    let task: TaskModel
    let onRun: () -> Void
    let onToggle: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onSelect: () -> Void
    @Environment(\.themeColors) var theme
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: DesignToken.Spacing.space3) {
            // Status indicator
            Circle()
                .fill(task.enabled ? DesignToken.Colors.statusSuccess : DesignToken.Colors.statusDisabled)
                .frame(width: 8, height: 8)

            // Task icon
            Image(systemName: task.type.icon)
                .font(.system(size: 18))
                .foregroundColor(task.enabled ? task.type.color : theme.textTertiary)
                .frame(width: 24)

            // Task info
            VStack(alignment: .leading, spacing: 4) {
                Text(task.name)
                    .font(DesignToken.Typography.uiFont(size: 15, weight: .semibold))
                    .foregroundColor(task.enabled ? theme.textPrimary : theme.textTertiary)
                    .lineLimit(1)

                HStack(spacing: DesignToken.Spacing.space2) {
                    if task.trigger == .cron, let expr = task.cronExpression {
                        Text(expr)
                            .font(DesignToken.Typography.codeFont(size: 12))
                            .foregroundColor(theme.textTertiary)
                    }
                    Text("·")
                        .foregroundColor(theme.textTertiary)
                    Text(task.enabled ? "已启用" : "已禁用")
                        .font(DesignToken.Typography.uiFont(size: 12))
                        .foregroundColor(task.enabled ? DesignToken.Colors.statusSuccess : theme.textTertiary)
                }
            }

            Spacer()

            // Badges
            HStack(spacing: DesignToken.Spacing.space2) {
                TypeBadge(type: task.type)
                TriggerBadge(trigger: task.trigger, cronExpression: task.cronExpression)
            }

            // Action buttons
            HStack(spacing: DesignToken.Spacing.space1) {
                IconActionButton("bolt.fill", color: DesignToken.Colors.statusRunning, tooltip: "立即执行") {
                    onRun()
                }
                IconActionButton(task.enabled ? "pause.fill" : "play.fill", tooltip: task.enabled ? "禁用" : "启用") {
                    onToggle()
                }
                IconActionButton("pencil", tooltip: "编辑") {
                    onEdit()
                }
                IconActionButton("trash", color: DesignToken.Colors.statusFailed, tooltip: "删除") {
                    onDelete()
                }
            }
        }
        .padding(DesignToken.Spacing.space4)
        .liquidGlassCard(interactive: true)
        .scaleEffect(isHovered && !reduceMotion ? 1.01 : 1)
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

struct PrimaryButton: View {
    let title: String
    let icon: String?
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.themeColors) var theme

    init(_ title: String, icon: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: DesignToken.Spacing.space2) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                }
                Text(title)
                    .font(DesignToken.Typography.uiFont(size: 14, weight: .semibold))
            }
            .foregroundColor(.white)
            .padding(.horizontal, DesignToken.Spacing.space4)
            .padding(.vertical, DesignToken.Spacing.space2 + 4)
            .background(theme.accent)
            .clipShape(Capsule())
            .overlay {
                Capsule()
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.35), .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.5
                    )
            }
            .shadow(
                color: theme.accent.opacity(isHovered ? 0.4 : 0),
                radius: isHovered ? 10 : 4,
                x: 0,
                y: isHovered ? 4 : 2
            )
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { hovering in
            withAnimation(DesignToken.Motion.hover) {
                isHovered = hovering
            }
        }
    }
}

enum SecondaryButtonTone {
    case normal
    case destructive
}

struct SecondaryButton: View {
    let title: String
    let tone: SecondaryButtonTone
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.themeColors) var theme

    init(_ title: String, tone: SecondaryButtonTone = .normal, action: @escaping () -> Void) {
        self.title = title
        self.tone = tone
        self.action = action
    }

    private var strokeColor: Color {
        tone == .destructive ? DesignToken.Colors.statusFailed : theme.accent
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(DesignToken.Typography.uiFont(size: 14, weight: .medium))
                .foregroundColor(strokeColor)
                .padding(.horizontal, DesignToken.Spacing.space4)
                .padding(.vertical, DesignToken.Spacing.space2 + 4)
                .background(
                    strokeColor.opacity(isHovered ? 0.1 : 0)
                )
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(strokeColor, lineWidth: 1.5)
                )
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { hovering in
            withAnimation(DesignToken.Motion.hover) {
                isHovered = hovering
            }
        }
    }
}

/// Unified compact icon button for card/row actions — hover reveals a soft circular backdrop.
struct IconActionButton: View {
    let icon: String
    let color: Color?
    let tooltip: String
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.themeColors) var theme

    init(
        _ icon: String,
        color: Color? = nil,
        tooltip: String,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.color = color
        self.tooltip = tooltip
        self.action = action
    }

    private var resolvedColor: Color {
        color ?? theme.textSecondary
    }

    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(isHovered ? resolvedColor : resolvedColor.opacity(0.75))
                .frame(width: 30, height: 30)
                .background(
                    Circle()
                        .fill(isHovered ? resolvedColor.opacity(0.14) : Color.clear)
                )
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.88))
        .onHover { hovering in
            withAnimation(DesignToken.Motion.hover) {
                isHovered = hovering
            }
        }
        .help(tooltip)
        .accessibilityLabel(tooltip)
    }
}

struct SearchField: View {
    @Binding var text: String
    let placeholder: String
    @FocusState private var isFocused: Bool
    @Environment(\.themeColors) var theme

    var body: some View {
        HStack(spacing: DesignToken.Spacing.space2) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14))
                .foregroundColor(isFocused ? theme.accent : theme.textTertiary)

            TextField(placeholder, text: $text)
                .font(DesignToken.Typography.uiFont(size: 14))
                .foregroundColor(theme.textPrimary)
                .textFieldStyle(.plain)
                .focused($isFocused)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(theme.textTertiary)
                }
                .buttonStyle(.plain)
                .help("清空搜索")
            }
        }
        .padding(.horizontal, DesignToken.Spacing.space3)
        .padding(.vertical, DesignToken.Spacing.space2)
        .background(theme.surfacePrimary.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: DesignToken.Radius.sm))
        .overlay(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .stroke(isFocused ? theme.accent.opacity(0.6) : theme.borderSubtle, lineWidth: 1)
        )
        .animation(DesignToken.Motion.hover, value: isFocused)
    }
}

struct SectionHeader: View {
    let title: String
    let icon: String?
    @Environment(\.themeColors) var theme

    init(_ title: String, icon: String? = nil) {
        self.title = title
        self.icon = icon
    }

    var body: some View {
        HStack(spacing: DesignToken.Spacing.space2) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DesignToken.Colors.statusRunning)
            }
            Text(title)
                .font(DesignToken.Typography.uiFont(size: 13, weight: .semibold))
                .foregroundColor(theme.textSecondary)
                .textCase(.uppercase)
            Spacer()
        }
        .padding(.bottom, DesignToken.Spacing.space2)
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let description: String
    let actionTitle: String?
    let actionIcon: String?
    let action: (() -> Void)?
    @Environment(\.themeColors) var theme

    init(
        icon: String,
        title: String,
        description: String,
        actionTitle: String? = nil,
        actionIcon: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.description = description
        self.actionTitle = actionTitle
        self.actionIcon = actionIcon
        self.action = action
    }

    var body: some View {
        VStack(spacing: DesignToken.Spacing.space4) {
            Image(systemName: icon)
                .font(.system(size: 48))
                .foregroundColor(theme.textTertiary)

            Text(title)
                .font(DesignToken.Typography.uiFont(size: 18, weight: .semibold))
                .foregroundColor(theme.textPrimary)

            Text(description)
                .font(DesignToken.Typography.uiFont(size: 14))
                .foregroundColor(theme.textSecondary)
                .multilineTextAlignment(.center)

            if let actionTitle = actionTitle, let action = action {
                PrimaryButton(actionTitle, icon: actionIcon, action: action)
                    .padding(.top, DesignToken.Spacing.space2)
            }
        }
        .padding(DesignToken.Spacing.space8)
    }
}
