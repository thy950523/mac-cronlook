import SwiftUI

struct SidebarView: View {
    @Bindable var viewModel: TaskSchedulerViewModel
    @Bindable var themeManager: ThemeManager
    @Environment(\.themeColors) var theme

    var body: some View {
        VStack(spacing: 0) {
            // Logo area
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(.ultraThinMaterial)
                        .frame(width: 36, height: 36)

                    Image(systemName: "clock.badge.checkmark")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(hex: "0A84FF"), Color(hex: "5E5CE6")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                )

                Text("TaskScheduler")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(theme.textPrimary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    colors: [Color(hex: "0A84FF").opacity(0.15), Color.clear],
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
                    )
                    .onTapGesture {
                        viewModel.selectedSidebarItem = item
                        if item == .tasks && viewModel.selectedTask != nil {
                            viewModel.selectedTask = nil
                        }
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 12)

            Spacer()

            // MCP Status indicator
            VStack(spacing: 0) {
                Divider()
                    .background(theme.borderSubtle)

                HStack(spacing: 8) {
                    Circle()
                        .fill(viewModel.mcpConnected ? Color.green : Color.red)
                        .frame(width: 8, height: 8)
                        .shadow(color: viewModel.mcpConnected ? Color.green.opacity(0.6) : Color.red.opacity(0.6), radius: 4)

                    Text("MCP")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textSecondary)

                    Spacer()

                    Text(viewModel.mcpConnected ? "在线" : "离线")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(viewModel.mcpConnected ? .green : .red)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(.ultraThinMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(theme.borderSubtle, lineWidth: 0.5)
                        )
                )
            }
            .padding(12)
        }
        .background(theme.background)
    }
}

struct SidebarItemView: View {
    let item: TaskSchedulerViewModel.SidebarItem
    let isSelected: Bool
    let badge: Int?
    @Environment(\.themeColors) var theme

    var icon: String {
        switch item {
        case .tasks: return "gearshape.2"
        case .executions: return "clock"
        case .settings: return "gearshape"
        case .mcpStatus: return "server.rack"
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(isSelected ? Color(hex: "0A84FF") : theme.textSecondary)
                .frame(width: 20)

            Text(item.rawValue)
                .font(.system(size: 13))
                .foregroundColor(isSelected ? Color(hex: "0A84FF") : theme.textPrimary)

            if let badge = badge {
                Spacer()
                Text("\(badge)")
                    .font(.system(size: 11, weight: .medium))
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
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? Color(hex: "0A84FF").opacity(0.12) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color(hex: "0A84FF").opacity(0.25) : Color.clear, lineWidth: 1)
        )
    }
}
