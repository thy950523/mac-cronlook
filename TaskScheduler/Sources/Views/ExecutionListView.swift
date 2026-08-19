import SwiftUI

// MARK: - Execution List View

struct ExecutionListView: View {
    @Bindable var viewModel: TaskSchedulerViewModel
    @State private var selectedTaskFilter: TaskModel?
    @State private var selectedStatusFilter: ExecutionStatus?
    @State private var showCleanupAlert = false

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
            PageHeader("执行历史", icon: .clock) {
                SecondaryButton("清理记录", icon: .broom) {
                    showCleanupAlert = true
                }
            }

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
                        icon: .folder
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
                        icon: .list
                    )
                }
                .menuStyle(.borderlessButton)

                Spacer()
            }
            .padding(.horizontal, DesignToken.Spacing.space6)
            .padding(.vertical, DesignToken.Spacing.space4)

            // Content
            if filteredExecutions.isEmpty {
                Spacer()
                EmptyStateView(
                    icon: .clock,
                    title: "暂无执行记录",
                    description: "任务执行后会在这里显示历史记录"
                )
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: DesignToken.Spacing.space5, content: {
                        ForEach(filteredExecutions, id: \.0) { dateGroup in
                            VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                                Text(dateGroup.0)
                                    .font(DesignToken.Typography.uiFont(size: 13, weight: .bold))
                                    .foregroundColor(DesignToken.Colors.inkSoft)

                                VStack(spacing: 0) {
                                    ForEach(Array(dateGroup.1.enumerated()), id: \.element.id) { index, execution in
                                        ExecutionRow(execution: execution)
                                        if index < dateGroup.1.count - 1 {
                                            Rectangle()
                                                .fill(DesignToken.Colors.divider)
                                                .frame(height: 1)
                                                .padding(.horizontal, DesignToken.Spacing.space3)
                                        }
                                    }
                                }
                                .inkCard()
                            }
                        }
                    })
                    .padding(DesignToken.Spacing.space6)
                }
            }
        }
        .background(DesignToken.Colors.paper)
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

/// 筛选芯片 — 墨框纸片按钮，悬停染悬浮蓝。
struct FilterChip: View {
    let title: String
    let icon: SketchIcon.Name
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: DesignToken.Spacing.space2) {
            SketchIcon(icon, size: 15, weight: 1.3)
            Text(title)
                .font(DesignToken.Typography.uiFont(size: 13, weight: .medium))
            SketchIcon(.chevronDown, size: 13, weight: 1.3, color: DesignToken.Colors.inkSoft)
        }
        .foregroundColor(DesignToken.Colors.ink)
        .padding(.horizontal, DesignToken.Spacing.space3)
        .padding(.vertical, DesignToken.Spacing.space2)
        .background(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .fill(isHovered ? DesignToken.Colors.blueHover : DesignToken.Colors.paper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.border)
        )
        .animation(DesignToken.Motion.hover, value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
        .handCursor()
    }
}
