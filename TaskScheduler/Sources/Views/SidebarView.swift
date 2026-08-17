import SwiftUI

struct SidebarView: View {
    @Bindable var viewModel: TaskSchedulerViewModel
    @Bindable var themeManager: ThemeManager
    @Environment(\.themeColors) var theme

    var body: some View {
        VStack(spacing: 0) {
            // Logo area
            HStack(spacing: DesignToken.Spacing.space3) {
                ZStack {
                    RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                        .fill(.ultraThinMaterial)
                        .frame(width: 36, height: 36)

                    Image(systemName: "clock.badge.checkmark")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(DesignToken.Colors.brandGradient)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                        .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                )

                Text("TaskScheduler")
                    .font(DesignToken.Typography.uiFont(size: 15, weight: .bold))
                    .foregroundColor(theme.textPrimary)
            }
            .padding(DesignToken.Spacing.space4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    stops: [
                        .init(color: theme.accent.opacity(0.15), location: 0),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )

            Divider()
                .background(theme.borderSubtle)

            // Navigation items
            VStack(alignment: .leading, spacing: 2) {
                ForEach(TaskSchedulerViewModel.SidebarItem.allCases, id: \.self) { item in
                    SidebarItemView(
                        item: item,
                        isSelected: viewModel.selectedSidebarItem == item,
                        badge: item == .tasks ? viewModel.tasks.count : nil
                    ) {
                        withAnimation(DesignToken.Motion.selection) {
                            viewModel.selectedSidebarItem = item
                            if item == .tasks && viewModel.selectedTask != nil {
                                viewModel.selectedTask = nil
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, DesignToken.Spacing.space2)
            .padding(.top, DesignToken.Spacing.space3)

            Spacer()

            // MCP Status indicator
            VStack(spacing: 0) {
                Divider()
                    .background(theme.borderSubtle)

                HStack(spacing: DesignToken.Spacing.space2) {
                    PulsingStatusDot(
                        color: viewModel.mcpConnected
                            ? DesignToken.Colors.statusSuccess
                            : DesignToken.Colors.statusFailed
                    )

                    Text("MCP")
                        .font(DesignToken.Typography.uiFont(size: 12))
                        .foregroundColor(theme.textSecondary)

                    Spacer()

                    Text(viewModel.mcpConnected ? "在线" : "离线")
                        .font(DesignToken.Typography.uiFont(size: 11, weight: .semibold))
                        .foregroundColor(viewModel.mcpConnected ? DesignToken.Colors.statusSuccess : DesignToken.Colors.statusFailed)
                }
                .padding(.horizontal, DesignToken.Spacing.space3)
                .padding(.vertical, DesignToken.Spacing.space3)
                .background(
                    RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                        .fill(.ultraThinMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                                .stroke(theme.borderSubtle, lineWidth: 0.5)
                        )
                )
            }
            .padding(DesignToken.Spacing.space3)
        }
        .background(theme.background)
    }
}

/// Status dot with a subtle breathing halo — signals liveness at a glance.
struct PulsingStatusDot: View {
    let color: Color
    @State private var pulsing = false
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(pulsing ? 0 : 0.55), lineWidth: 2)
                .scaleEffect(pulsing ? 2.1 : 1)
                .opacity(pulsing ? 0 : 1)

            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
                .shadow(color: color.opacity(0.6), radius: 4)
        }
        .frame(width: 8, height: 8)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) {
                pulsing = true
            }
        }
    }
}

struct SidebarItemView: View {
    let item: TaskSchedulerViewModel.SidebarItem
    let isSelected: Bool
    let badge: Int?
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.themeColors) var theme

    var icon: String {
        switch item {
        case .tasks: return "gearshape.2"
        case .executions: return "clock"
        case .settings: return "gearshape"
        case .mcpStatus: return "server.rack"
        }
    }

    private var backgroundColor: Color {
        if isSelected {
            return theme.accent.opacity(0.12)
        }
        return isHovered ? theme.surfaceSecondary.opacity(0.7) : .clear
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: DesignToken.Spacing.space3) {
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundColor(isSelected ? theme.accent : theme.textSecondary)
                    .frame(width: 20)

                Text(item.rawValue)
                    .font(DesignToken.Typography.uiFont(size: 13, weight: isSelected ? .medium : .regular))
                    .foregroundColor(isSelected ? theme.accent : theme.textPrimary)

                if let badge = badge {
                    Spacer()
                    Text("\(badge)")
                        .font(DesignToken.Typography.uiFont(size: 11, weight: .medium))
                        .foregroundColor(theme.textSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(theme.surfaceSecondary)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(theme.borderSubtle, lineWidth: 0.5)
                        )
                }

                Spacer()
            }
            .padding(.horizontal, DesignToken.Spacing.space3)
            .padding(.vertical, DesignToken.Spacing.space2)
            .background(
                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                    .stroke(isSelected ? theme.accent.opacity(0.25) : .clear, lineWidth: 1)
            )
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.97))
        .onHover { hovering in
            withAnimation(DesignToken.Motion.hover) {
                isHovered = hovering
            }
        }
        .accessibilityLabel(item.rawValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
