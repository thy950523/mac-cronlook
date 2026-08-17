import SwiftUI

// MARK: - Execution List View

struct ExecutionListView: View {
    @Bindable var viewModel: TaskSchedulerViewModel
    @Bindable var themeManager: ThemeManager
    @State private var selectedTaskFilter: TaskModel?
    @State private var selectedStatusFilter: ExecutionStatus?
    @State private var showCleanupAlert = false
    @Environment(\.themeColors) var theme

    var filteredExecutions: [(String, [ExecutionModel])] {
        var executions = viewModel.executions

        if let task = selectedTaskFilter {
            executions = executions.filter { $0.taskId == task.id }
        }

        if let status = selectedStatusFilter {
            executions = executions.filter { $0.status == status }
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "M月d日"
        let grouped = Dictionary(grouping: executions) { formatter.string(from: $0.startedAt ?? Date()) }
        return grouped.sorted { lhs, rhs in
            let formatter = DateFormatter()
            formatter.dateFormat = "M月d日"
            guard let d1 = formatter.date(from: lhs.key),
                  let d2 = formatter.date(from: rhs.key) else { return false }
            return d1 > d2
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            PageHeader("执行历史", themeManager: themeManager) {
                SecondaryButton("清理记录") {
                    showCleanupAlert = true
                }
            }
            .padding(.horizontal, DesignToken.Spacing.space5)
            .padding(.top, DesignToken.Spacing.space4)
            .padding(.bottom, DesignToken.Spacing.space4)

            // Filters
            HStack(spacing: DesignToken.Spacing.space3) {
                Menu {
                    Button("全部任务") {
                        selectedTaskFilter = nil
                    }
                    Divider()
                    ForEach(viewModel.tasks) { task in
                        Button(task.name) {
                            selectedTaskFilter = task
                        }
                    }
                } label: {
                    FilterChip(
                        title: selectedTaskFilter?.name ?? "全部任务",
                        icon: "folder"
                    )
                }
                .menuStyle(.borderlessButton)

                Menu {
                    Button("全部状态") {
                        selectedStatusFilter = nil
                    }
                    Divider()
                    ForEach(ExecutionStatus.allCases) { status in
                        Button {
                            selectedStatusFilter = status
                        } label: {
                            Label(status.displayName, systemImage: status.icon)
                        }
                    }
                } label: {
                    FilterChip(
                        title: selectedStatusFilter?.displayName ?? "全部状态",
                        icon: "circle.grid.2x2"
                    )
                }
                .menuStyle(.borderlessButton)

                Spacer()
            }
            .padding(.horizontal, DesignToken.Spacing.space6)
            .padding(.bottom, DesignToken.Spacing.space4)

            // Content
            if filteredExecutions.isEmpty {
                Spacer()
                EmptyStateView(
                    icon: "clock",
                    title: "暂无执行记录",
                    description: "任务执行后会在这里显示历史记录"
                )
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: DesignToken.Spacing.space4, content: {
                        ForEach(filteredExecutions, id: \.0) { dateGroup in
                            VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                                Text(dateGroup.0)
                                    .font(DesignToken.Typography.uiFont(size: 13, weight: .semibold))
                                    .foregroundColor(theme.textTertiary)
                                    .textCase(.uppercase)

                                VStack(spacing: 0) {
                                    ForEach(Array(dateGroup.1.enumerated()), id: \.element.id) { index, execution in
                                        ExecutionRow(execution: execution)
                                        if index < dateGroup.1.count - 1 {
                                            Divider().background(theme.borderSubtle)
                                        }
                                    }
                                }
                                .liquidGlassCard()
                            }
                        }
                    })
                    .padding(DesignToken.Spacing.space6)
                }
            }
        }
        .background(theme.background)
        .alert("清理记录", isPresented: $showCleanupAlert) {
            Button("取消", role: .cancel) { }
            Button("清理", role: .destructive) {
                // Cleanup action
            }
        } message: {
            Text("确定要清理 30 天前的执行记录吗？此操作不可撤销。")
        }
    }
}

struct FilterChip: View {
    let title: String
    let icon: String
    @State private var isHovered = false
    @Environment(\.themeColors) var theme

    var body: some View {
        HStack(spacing: DesignToken.Spacing.space2) {
            Image(systemName: icon)
                .font(.system(size: 12))
            Text(title)
                .font(DesignToken.Typography.uiFont(size: 13))
            Image(systemName: "chevron.down")
                .font(.system(size: 10))
        }
        .foregroundColor(isHovered ? theme.textPrimary : theme.textSecondary)
        .padding(.horizontal, DesignToken.Spacing.space3)
        .padding(.vertical, DesignToken.Spacing.space2)
        .background(
            theme.surfaceSecondary.opacity(isHovered ? 0.8 : 0.4)
        )
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(isHovered ? theme.accent.opacity(0.5) : theme.borderSubtle, lineWidth: 1)
        )
        .animation(DesignToken.Motion.hover, value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
        .handCursor()
    }
}
