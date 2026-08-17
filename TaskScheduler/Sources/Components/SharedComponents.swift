import SwiftUI

// MARK: - Shared Components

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
                    .foregroundColor(theme.textSecondary)
                }
                .buttonStyle(.plain)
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
                Button {
                    onRun()
                } label: {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 14))
                        .foregroundColor(DesignToken.Colors.statusRunning)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .help("立即执行")

                Button {
                    onToggle()
                } label: {
                    Image(systemName: task.enabled ? "pause.fill" : "play.fill")
                        .font(.system(size: 14))
                        .foregroundColor(theme.textSecondary)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .help(task.enabled ? "禁用" : "启用")

                Button {
                    onEdit()
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 14))
                        .foregroundColor(theme.textSecondary)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .help("编辑")

                Button {
                    onDelete()
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 14))
                        .foregroundColor(DesignToken.Colors.statusFailed)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .help("删除")
            }
        }
        .padding(DesignToken.Spacing.space4)
        .background(isHovered ? theme.surfaceSecondary.opacity(0.5) : theme.surfacePrimary.opacity(0.6))
        .liquidGlassCard()
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect()
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
    }
}

struct PrimaryButton: View {
    let title: String
    let icon: String?
    let action: () -> Void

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
            .background(DesignToken.Colors.statusRunning)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct SecondaryButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(DesignToken.Typography.uiFont(size: 14, weight: .medium))
                .foregroundColor(DesignToken.Colors.statusRunning)
                .padding(.horizontal, DesignToken.Spacing.space4)
                .padding(.vertical, DesignToken.Spacing.space2 + 4)
                .background(.clear)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(DesignToken.Colors.statusRunning, lineWidth: 1.5)
                )
        }
        .buttonStyle(.plain)
    }
}

struct SearchField: View {
    @Binding var text: String
    let placeholder: String
    @Environment(\.themeColors) var theme

    var body: some View {
        HStack(spacing: DesignToken.Spacing.space2) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14))
                .foregroundColor(theme.textTertiary)

            TextField(placeholder, text: $text)
                .font(DesignToken.Typography.uiFont(size: 14))
                .foregroundColor(theme.textPrimary)
                .textFieldStyle(.plain)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(theme.textTertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, DesignToken.Spacing.space3)
        .padding(.vertical, DesignToken.Spacing.space2)
        .background(theme.surfacePrimary.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: DesignToken.Radius.sm))
        .overlay(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .stroke(theme.borderSubtle, lineWidth: 1)
        )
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
    let action: (() -> Void)?
    @Environment(\.themeColors) var theme

    init(
        icon: String,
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
                PrimaryButton(actionTitle, icon: "plus", action: action)
                    .padding(.top, DesignToken.Spacing.space2)
            }
        }
        .padding(DesignToken.Spacing.space8)
    }
}
