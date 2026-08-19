import SwiftUI

// MARK: - Task Detail View

struct TaskDetailView: View {
    let task: TaskModel
    @Bindable var viewModel: TaskSchedulerViewModel
    @State private var showEdit = false
    @State private var showDeleteAlert = false
    @State private var isBackHovered = false
    @State private var isViewAllHovered = false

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
                VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
                    Button {
                        viewModel.selectedTask = nil
                    } label: {
                        HStack(spacing: 4) {
                            SketchIcon(.chevronLeft, size: 14, weight: 1.3)
                            Text("返回")
                                .font(DesignToken.Typography.uiFont(size: 13, weight: .medium))
                        }
                        .foregroundColor(DesignToken.Colors.ink)
                        .padding(.horizontal, DesignToken.Spacing.space2)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                                .fill(isBackHovered ? DesignToken.Colors.blueHover : DesignToken.Colors.paper)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                                .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin)
                        )
                    }
                    .buttonStyle(InkFlatButtonStyle())
                    .onHover { hovering in
                        withAnimation(DesignToken.Motion.hover) {
                            isBackHovered = hovering
                        }
                    }

                    HStack(spacing: DesignToken.Spacing.space3) {
                        // 类型贴纸章 — 与 PageHeader 的页面图标同一语言
                        SketchIcon(task.type.sketchIcon, size: 18)
                            .frame(width: 34, height: 34)
                            .background(
                                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                                    .fill(DesignToken.Colors.blue)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                                    .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin)
                            )

                        VStack(alignment: .leading, spacing: DesignToken.Spacing.space1) {
                            Text(task.name)
                                .font(DesignToken.Typography.uiFont(size: 24, weight: .bold))
                                .foregroundColor(DesignToken.Colors.ink)

                            if let desc = task.description, !desc.isEmpty {
                                Text(desc)
                                    .font(DesignToken.Typography.uiFont(size: 14))
                                    .foregroundColor(DesignToken.Colors.inkSoft)
                            }
                        }
                    }
                }

                Spacer()

                HStack(spacing: DesignToken.Spacing.space2) {
                    SecondaryButton("编辑", icon: .pencil) {
                        showEdit = true
                    }
                    SecondaryButton("删除", icon: .trash, tone: .destructive) {
                        showDeleteAlert = true
                    }
                }
            }
            .padding(.horizontal, DesignToken.Spacing.space6)
            .padding(.vertical, DesignToken.Spacing.space4)
            .background(DesignToken.Colors.paper)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(DesignToken.Colors.line)
                    .frame(height: DesignToken.Line.border)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: DesignToken.Spacing.space5) {

                // Stats
                let runningCount = taskExecutions.filter { $0.status == .running }.count
                let pendingCount = taskExecutions.filter { $0.status == .pending }.count

                HStack(spacing: DesignToken.Spacing.space3) {
                    StatCard("运行中", value: "\(runningCount)", color: DesignToken.Colors.green)
                    StatCard("待执行", value: "\(pendingCount)", color: DesignToken.Colors.yellow)
                    StatCard("成功", value: "\(successCount)", color: DesignToken.Colors.green)
                    StatCard("失败", value: "\(failedCount)", color: DesignToken.Colors.rust)
                }

                if avgDuration > 0 {
                    HStack(spacing: DesignToken.Spacing.space3) {
                        StatCard("平均耗时", value: String(format: "%.1fs", avgDuration), color: DesignToken.Colors.blue)
                        let rate = taskExecutions.isEmpty ? 0 : Double(successCount) / Double(successCount + failedCount) * 100
                        StatCard("成功率", value: String(format: "%.0f%%", rate), color: DesignToken.Colors.green)
                        Spacer().frame(maxWidth: .infinity)
                        Spacer().frame(maxWidth: .infinity)
                    }
                }

                // Configuration
                SectionHeader("任务配置", icon: .gear)

                VStack(spacing: 0) {
                    ConfigRow(label: "类型", value: task.type.displayName)
                    ConfigDivider()
                    ConfigRow(label: "触发方式", value: task.trigger.displayName)
                    if task.trigger == .cron, let expr = task.cronExpression {
                        ConfigDivider()
                        ConfigRow(label: "Cron 表达式", value: expr, isCode: true)
                    }
                    ConfigDivider()
                    ConfigRow(label: "超时时间", value: "\(task.timeoutSeconds) 秒")
                    if task.retryCount > 0 {
                        ConfigDivider()
                        ConfigRow(label: "失败重试", value: "\(task.retryCount) 次，间隔 \(task.retryInterval) 秒")
                    }
                    ConfigDivider()
                    ConfigRow(label: "状态", value: task.enabled ? "已启用" : "已停用")
                }
                .inkCard()

                // Task content
                if task.type == .shell || task.type == .python {
                    SectionHeader("命令内容", icon: .terminal)
                    CodeBlock(code: task.command ?? "", language: task.scriptInterpreter)
                } else if task.type == .http {
                    SectionHeader("请求配置", icon: .globe)
                    VStack(spacing: 0) {
                        ConfigRow(label: "URL", value: task.url ?? "", isCode: true)
                        ConfigDivider()
                        ConfigRow(label: "方法", value: task.method ?? "GET")
                    }
                    .inkCard()
                }

                // Recent executions
                if !taskExecutions.isEmpty {
                    SectionHeader("最近执行", icon: .clock)

                    VStack(spacing: 0) {
                        ForEach(Array(taskExecutions.prefix(5).enumerated()), id: \.element.id) { index, execution in
                            ExecutionRow(execution: execution)
                            if index < min(4, taskExecutions.count - 1) {
                                Rectangle()
                                    .fill(DesignToken.Colors.divider)
                                    .frame(height: 1)
                                    .padding(.horizontal, DesignToken.Spacing.space3)
                            }
                        }
                    }
                    .inkCard()

                    HStack {
                        Spacer()
                        Button {
                            viewModel.selectedSidebarItem = .executions
                        } label: {
                            HStack(spacing: 4) {
                                Text("查看全部执行历史")
                                    .font(DesignToken.Typography.uiFont(size: 13, weight: .medium))
                                SketchIcon(.arrowRight, size: 14, weight: 1.3)
                            }
                            .foregroundColor(DesignToken.Colors.ink)
                            .padding(.horizontal, DesignToken.Spacing.space2)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                                    .fill(isViewAllHovered ? DesignToken.Colors.blueHover : DesignToken.Colors.paper)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                                    .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin)
                            )
                        }
                        .buttonStyle(InkFlatButtonStyle())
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
                    PrimaryButton("立即执行", icon: .bolt) {
                        viewModel.runTask(task)
                    }
                    .padding(.top, DesignToken.Spacing.space3)
                }
            }
            .padding(DesignToken.Spacing.space6)
                }
            }
            .background(DesignToken.Colors.paper)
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

/// 配置卡内分隔线
struct ConfigDivider: View {
    var body: some View {
        Rectangle()
            .fill(DesignToken.Colors.divider)
            .frame(height: 1)
            .padding(.horizontal, DesignToken.Spacing.space3)
    }
}

struct ConfigRow: View {
    let label: String
    let value: String
    var isCode: Bool = false

    var body: some View {
        HStack {
            Text(label)
                .font(DesignToken.Typography.uiFont(size: 14))
                .foregroundColor(DesignToken.Colors.inkSoft)
                .frame(width: 110, alignment: .leading)

            if isCode {
                Text(value)
                    .font(DesignToken.Typography.codeFont())
                    .foregroundColor(DesignToken.Colors.ink)
            } else {
                Text(value)
                    .font(DesignToken.Typography.uiFont(size: 14))
                    .foregroundColor(DesignToken.Colors.ink)
            }

            Spacer()
        }
        .padding(.horizontal, DesignToken.Spacing.space4)
        .padding(.vertical, DesignToken.Spacing.space3)
    }
}

/// 执行记录行 — 点击展开输出详情。
struct ExecutionRow: View {
    let execution: ExecutionModel
    @State private var isExpanded = false
    @State private var isHovered = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: DesignToken.Spacing.space3) {
                StatusBadge(execution.status, compact: false)

                Text(execution.taskName)
                    .font(DesignToken.Typography.uiFont(size: 14, weight: .medium))
                    .foregroundColor(DesignToken.Colors.ink)
                    .lineLimit(1)

                if execution.attempt > 1 {
                    Text("重试 \(execution.attempt - 1)")
                        .font(DesignToken.Typography.uiFont(size: 10, weight: .bold))
                        .foregroundColor(DesignToken.Colors.ink)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 4)
                                .fill(DesignToken.Colors.yellow)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(DesignToken.Colors.line, lineWidth: 1)
                        )
                }

                Spacer()

                if let started = execution.startedAt {
                    Text(formatTime(started))
                        .font(DesignToken.Typography.uiFont(size: 12))
                        .foregroundColor(DesignToken.Colors.inkFaint)
                }

                if execution.durationSeconds > 0 {
                    Text(String(format: "%.1fs", execution.durationSeconds))
                        .font(DesignToken.Typography.codeFont(size: 12))
                        .foregroundColor(DesignToken.Colors.inkSoft)
                }

                SketchIcon(.chevronDown, size: 14, weight: 1.3,
                           color: isHovered ? DesignToken.Colors.ink : DesignToken.Colors.inkFaint)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .padding(.horizontal, DesignToken.Spacing.space4)
            .padding(.vertical, DesignToken.Spacing.space3)
            .background(
                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                    .fill(isHovered ? DesignToken.Colors.blueHover : Color.clear)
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
                            .font(DesignToken.Typography.uiFont(size: 11, weight: .bold))
                            .foregroundColor(DesignToken.Colors.inkSoft)
                        if let body = execution.httpResponseBody, !body.isEmpty {
                            CodeBlock(code: body, language: nil)
                        } else {
                            Text("（无响应体）")
                                .font(DesignToken.Typography.uiFont(size: 12))
                                .foregroundColor(DesignToken.Colors.inkFaint)
                        }
                    }

                    if let output = execution.output, !output.isEmpty {
                        Text("标准输出")
                            .font(DesignToken.Typography.uiFont(size: 11, weight: .bold))
                            .foregroundColor(DesignToken.Colors.inkSoft)
                        CodeBlock(code: output, language: nil)
                    }

                    if let errorOutput = execution.errorOutput, !errorOutput.isEmpty {
                        Text("标准错误")
                            .font(DesignToken.Typography.uiFont(size: 11, weight: .bold))
                            .foregroundColor(DesignToken.Colors.rust)
                        CodeBlock(code: errorOutput, language: nil)
                    }
                }
                .padding(DesignToken.Spacing.space4)
                .background(DesignToken.Colors.blueWash)
            }
        }
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}
