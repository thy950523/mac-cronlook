import SwiftUI

// MARK: - Task Detail View

struct TaskDetailView: View {
    let task: TaskModel
    @Bindable var viewModel: TaskSchedulerViewModel
    @Bindable var themeManager: ThemeManager
    @State private var showEdit = false
    @State private var showDeleteAlert = false
    @State private var isBackHovered = false
    @State private var isViewAllHovered = false
    @Environment(\.themeColors) var theme

    var taskExecutions: [ExecutionModel] {
        viewModel.executionsForTask(task)
    }

    var successCount: Int {
        taskExecutions.filter { $0.status == .success }.count
    }

    var failedCount: Int {
        taskExecutions.filter { $0.status == .failed || $0.status == .timeout }.count
    }

    var avgDuration: Double {
        let completed = taskExecutions.filter { $0.status == .success }
        guard !completed.isEmpty else { return 0 }
        return completed.map { $0.durationSeconds }.reduce(0, +) / Double(completed.count)
    }

    var body: some View {
        VStack(spacing: 0) {
            // 置顶头部：返回/编辑/删除按钮不随内容滚动，始终可见
            HStack {
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space1) {                        HStack {
                            Button {
                                viewModel.selectedTask = nil
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "chevron.left")
                                        .font(.system(size: 12, weight: .semibold))
                                    Text("返回")
                                        .font(DesignToken.Typography.uiFont(size: 14))
                                }
                                .foregroundColor(theme.accent)
                                .padding(.horizontal, DesignToken.Spacing.space2)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                                        .fill(isBackHovered ? theme.accent.opacity(0.1) : Color.clear)
                                )
                            }
                            .buttonStyle(PressableButtonStyle(pressedScale: 0.95))
                            .onHover { hovering in
                                withAnimation(DesignToken.Motion.hover) {
                                    isBackHovered = hovering
                                }
                            }
                        }

                        Text(task.name)
                            .font(DesignToken.Typography.uiFont(size: 24, weight: .bold))
                            .foregroundColor(theme.textPrimary)

                        if let desc = task.description, !desc.isEmpty {
                            Text(desc)
                                .font(DesignToken.Typography.uiFont(size: 14))
                                .foregroundColor(theme.textSecondary)
                        }
                    }

                    Spacer()

                    ThemeToggleButton(isDarkMode: $themeManager.isDarkMode)

                    HStack(spacing: DesignToken.Spacing.space2) {
                        SecondaryButton("编辑") {
                            showEdit = true
                        }
                        SecondaryButton("删除", tone: .destructive) {
                            showDeleteAlert = true
                        }
                    }
                }
                .padding(.horizontal, DesignToken.Spacing.space5)
                .padding(.vertical, DesignToken.Spacing.space3)
                .liquidGlassCard(cornerRadius: DesignToken.Radius.xl)
                .padding(.horizontal, DesignToken.Spacing.space6)
                .padding(.top, DesignToken.Spacing.space4)
                .padding(.bottom, DesignToken.Spacing.space2)

            ScrollView {
                VStack(alignment: .leading, spacing: DesignToken.Spacing.space6) {

                // Stats
                let runningCount = taskExecutions.filter { $0.status == .running }.count
                let pendingCount = taskExecutions.filter { $0.status == .pending }.count

                HStack(spacing: DesignToken.Spacing.space3) {
                    StatCard("运行中", value: "\(runningCount)", color: DesignToken.Colors.statusRunning)
                    StatCard("待执行", value: "\(pendingCount)", color: DesignToken.Colors.statusWarning)
                    StatCard("成功", value: "\(successCount)", color: DesignToken.Colors.statusSuccess)
                    StatCard("失败", value: "\(failedCount)", color: DesignToken.Colors.statusFailed)
                }

                if avgDuration > 0 {
                    HStack(spacing: DesignToken.Spacing.space3) {
                        StatCard("平均耗时", value: String(format: "%.1fs", avgDuration), color: DesignToken.Colors.statusRunning)
                        let rate = taskExecutions.isEmpty ? 0 : Double(successCount) / Double(successCount + failedCount) * 100
                        StatCard("成功率", value: String(format: "%.0f%%", rate), color: DesignToken.Colors.statusSuccess)
                        Spacer().frame(maxWidth: .infinity)
                        Spacer().frame(maxWidth: .infinity)
                    }
                }

                Divider().background(theme.borderSubtle)

                // Configuration
                SectionHeader("任务配置", icon: "gearshape.2")
                    .padding(.top, DesignToken.Spacing.space2)

                VStack(spacing: 0) {
                    ConfigRow(label: "类型", value: task.type.displayName)
                    ConfigRow(label: "触发方式", value: task.trigger.displayName)
                    if task.trigger == .cron, let expr = task.cronExpression {
                        ConfigRow(label: "Cron 表达式", value: expr, isCode: true)
                    }
                    ConfigRow(label: "超时时间", value: "\(task.timeoutSeconds) 秒")
                    if task.retryCount > 0 {
                        ConfigRow(label: "失败重试", value: "\(task.retryCount) 次，间隔 \(task.retryInterval) 秒")
                    }
                    ConfigRow(label: "状态", value: task.enabled ? "已启用" : "已禁用")
                }
                .liquidGlassCard()

                // Task content
                if task.type == .shell || task.type == .python {
                    SectionHeader("命令内容", icon: "terminal")
                    CodeBlock(code: task.command ?? "", language: task.scriptInterpreter)
                } else if task.type == .http {
                    SectionHeader("请求配置", icon: "network")
                    VStack(spacing: 0) {
                        ConfigRow(label: "URL", value: task.url ?? "", isCode: true)
                        ConfigRow(label: "方法", value: task.method ?? "GET")
                    }
                    .liquidGlassCard()
                }

                // Recent executions
                if !taskExecutions.isEmpty {
                    SectionHeader("最近执行", icon: "clock")
                        .padding(.top, DesignToken.Spacing.space2)

                    VStack(spacing: 0) {
                        ForEach(Array(taskExecutions.prefix(5).enumerated()), id: \.element.id) { index, execution in
                            ExecutionRow(execution: execution)
                            if index < min(4, taskExecutions.count - 1) {
                                Divider().background(theme.borderSubtle)
                            }
                        }
                    }
                    .liquidGlassCard()

                    HStack {
                        Spacer()
                        Button {
                            viewModel.selectedSidebarItem = .executions
                        } label: {
                            HStack(spacing: 4) {
                                Text("查看全部执行历史")
                                    .font(DesignToken.Typography.uiFont(size: 13))
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 12))
                            }
                            .foregroundColor(theme.accent)
                            .padding(.horizontal, DesignToken.Spacing.space2)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                                    .fill(isViewAllHovered ? theme.accent.opacity(0.12) : theme.accent.opacity(0.06))
                            )
                        }
                        .buttonStyle(PressableButtonStyle(pressedScale: 0.96))
                        .onHover { hovering in
                            withAnimation(DesignToken.Motion.hover) {
                                isViewAllHovered = hovering
                            }
                        }
                    }
                }

                // Run button
                HStack {
                    Spacer()
                    PrimaryButton("立即执行", icon: "bolt.fill") {
                        viewModel.runTask(task)
                    }
                    .padding(.top, DesignToken.Spacing.space4)
                }
            }
            .padding(DesignToken.Spacing.space6)
                }
            }
            .background(theme.background)
            .sheet(isPresented: $showEdit) {
            TaskFormView(viewModel: viewModel, mode: .edit(task))
        }
        .alert("确认删除", isPresented: $showDeleteAlert) {
            Button("取消", role: .cancel) { }
            Button("删除", role: .destructive) {
                viewModel.deleteTask(task)
                viewModel.selectedTask = nil
            }
        } message: {
            Text("确定要删除任务「\(task.name)」吗？此操作不可撤销。")
        }
    }
}

struct ConfigRow: View {
    let label: String
    let value: String
    var isCode: Bool = false
    @Environment(\.themeColors) var theme

    var body: some View {
        HStack {
            Text(label)
                .font(DesignToken.Typography.uiFont(size: 14))
                .foregroundColor(theme.textSecondary)
                .frame(width: 100, alignment: .leading)

            if isCode {
                Text(value)
                    .font(DesignToken.Typography.codeFont())
                    .foregroundColor(theme.textPrimary)
            } else {
                Text(value)
                    .font(DesignToken.Typography.uiFont(size: 14))
                    .foregroundColor(theme.textPrimary)
            }

            Spacer()
        }
        .padding(.horizontal, DesignToken.Spacing.space4)
        .padding(.vertical, DesignToken.Spacing.space3)
    }
}

struct ExecutionRow: View {
    let execution: ExecutionModel
    @State private var isExpanded = false
    @State private var isHovered = false
    @Environment(\.themeColors) var theme

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: DesignToken.Spacing.space3) {
                StatusBadge(execution.status, compact: true)

                Text(execution.taskName)
                    .font(DesignToken.Typography.uiFont(size: 14, weight: .medium))
                    .foregroundColor(theme.textPrimary)
                    .lineLimit(1)

                if execution.attempt > 1 {
                    Text("重试 \(execution.attempt - 1)")
                        .font(DesignToken.Typography.uiFont(size: 10, weight: .medium))
                        .foregroundColor(DesignToken.Colors.statusWarning)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().fill(DesignToken.Colors.statusWarning.opacity(0.12))
                        )
                }

                Spacer()

                if let started = execution.startedAt {
                    Text(formatTime(started))
                        .font(DesignToken.Typography.uiFont(size: 12))
                        .foregroundColor(theme.textTertiary)
                }

                if execution.durationSeconds > 0 {
                    Text(String(format: "%.1fs", execution.durationSeconds))
                        .font(DesignToken.Typography.codeFont(size: 12))
                        .foregroundColor(theme.textSecondary)
                }

                Image(systemName: "chevron.down")
                    .font(.system(size: 12))
                    .foregroundColor(isHovered ? theme.textSecondary : theme.textTertiary)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .padding(DesignToken.Spacing.space4)
            .background(
                theme.textPrimary.opacity(isHovered ? 0.03 : 0)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(DesignToken.Motion.expand) {
                    isExpanded.toggle()
                }
            }
            .onHover { hovering in
                withAnimation(DesignToken.Motion.hover) {
                    isHovered = hovering
                }
            }
            .handCursor()

            if isExpanded {
                VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                    if let httpStatusCode = execution.httpStatusCode {
                        Text("HTTP 响应 · \(httpStatusCode)")
                            .font(DesignToken.Typography.uiFont(size: 11, weight: .semibold))
                            .foregroundColor(theme.textTertiary)
                        if let body = execution.httpResponseBody, !body.isEmpty {
                            CodeBlock(code: body, language: nil)
                        } else {
                            Text("（无响应体）")
                                .font(DesignToken.Typography.uiFont(size: 12))
                                .foregroundColor(theme.textTertiary)
                        }
                    }

                    if let output = execution.output, !output.isEmpty {
                        Text("标准输出")
                            .font(DesignToken.Typography.uiFont(size: 11, weight: .semibold))
                            .foregroundColor(theme.textTertiary)
                        CodeBlock(code: output, language: nil)
                    }

                    if let errorOutput = execution.errorOutput, !errorOutput.isEmpty {
                        Text("标准错误")
                            .font(DesignToken.Typography.uiFont(size: 11, weight: .semibold))
                            .foregroundColor(DesignToken.Colors.statusFailed)
                        CodeBlock(code: errorOutput, language: nil)
                    }
                }
                .padding(DesignToken.Spacing.space4)
                .background(Color.black.opacity(0.2))
            }
        }
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}
