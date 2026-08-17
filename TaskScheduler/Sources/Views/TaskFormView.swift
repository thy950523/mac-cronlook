import SwiftUI

// MARK: - Task Form View

enum TaskFormMode: Identifiable {
    case create
    case edit(TaskModel)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let task): return task.id.uuidString
        }
    }
}

struct TaskFormView: View {
    @Bindable var viewModel: TaskSchedulerViewModel
    let mode: TaskFormMode
    @Environment(\.dismiss) private var dismiss
    @Environment(\.themeColors) var theme

    @State private var name: String = ""
    @State private var description: String = ""
    @State private var taskType: TaskType = .shell
    @State private var command: String = ""
    @State private var scriptInterpreter: String = "bash"
    @State private var url: String = ""
    @State private var method: String = "GET"
    @State private var headers: String = ""
    @State private var taskBody: String = ""
    @State private var trigger: TriggerType = .manual
    @State private var cronExpression: String = "*/15 * * * *"
    @State private var enabled: Bool = true
    @State private var timeoutSeconds: String = "300"
    @State private var retryCount: String = "0"
    @State private var retryInterval: String = "60"
    @State private var showAdvanced = false
    @State private var showCronHelp = false

    var isEdit: Bool {
        if case .edit = mode { return true }
        return false
    }

    var editingTask: TaskModel? {
        if case .edit(let task) = mode { return task }
        return nil
    }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty &&
        ((taskType == .http) ? !url.isEmpty : !command.isEmpty) &&
        ((trigger == .cron) ? !cronExpression.isEmpty : true)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignToken.Spacing.space6) {
                    SectionHeader("基础信息", icon: "info.circle")

                    FormField(label: "任务名称", text: $name, placeholder: "输入任务名称", required: true)

                    FormField(label: "描述（可选）", text: $description, placeholder: "描述任务用途", required: false, isMultiline: true)

                    SectionHeader("任务类型", icon: "gearshape.2")

                    HStack(spacing: DesignToken.Spacing.space3) {
                        ForEach(TaskType.allCases) { type in
                            TaskTypeSelector(
                                type: type,
                                isSelected: taskType == type
                            ) {
                                withAnimation(DesignToken.Motion.selection) {
                                    taskType = type
                                }
                            }
                        }
                    }

                    if taskType == .shell || taskType == .python {
                        SectionHeader("脚本配置", icon: "terminal")

                        if taskType == .shell {
                            PickerFormField(label: "解释器", selection: $scriptInterpreter, options: ["bash", "sh", "zsh"])
                        }

                        VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
                            HStack {
                                Text("命令内容")
                                    .font(DesignToken.Typography.uiFont(size: 14))
                                    .foregroundColor(theme.textSecondary)
                                Text("*")
                                    .foregroundColor(DesignToken.Colors.statusFailed)
                            }
                            CodeEditor(text: $command, placeholder: "输入脚本命令...")
                        }
                    } else if taskType == .http {
                        SectionHeader("请求配置", icon: "network")

                        FormField(label: "URL", text: $url, placeholder: "https://api.example.com/endpoint", required: true, isCode: true)

                        PickerFormField(label: "方法", selection: $method, options: ["GET", "POST", "PUT", "DELETE", "PATCH"])

                        FormField(label: "请求头（JSON）", text: $headers, placeholder: "{\"Content-Type\": \"application/json\"}", required: false, isCode: true, isMultiline: true)

                        FormField(label: "请求体", text: $taskBody, placeholder: "请求体内容", required: false, isCode: true, isMultiline: true)
                    }

                    SectionHeader("触发方式", icon: "clock")

                    HStack(spacing: DesignToken.Spacing.space3) {
                        ForEach(TriggerType.allCases) { t in
                            TriggerTypeSelector(
                                type: t,
                                isSelected: trigger == t
                            ) {
                                withAnimation(DesignToken.Motion.selection) {
                                    trigger = t
                                }
                            }
                        }
                    }

                    if trigger == .cron {
                        VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
                            HStack(spacing: DesignToken.Spacing.space2) {
                                Text("Cron 表达式")
                                    .font(DesignToken.Typography.uiFont(size: 14))
                                    .foregroundColor(theme.textSecondary)
                                Text("*")
                                    .foregroundColor(DesignToken.Colors.statusFailed)

                                Spacer()

                                Button {
                                    showCronHelp.toggle()
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "questionmark.circle")
                                        Text("帮助")
                                    }
                                    .font(DesignToken.Typography.uiFont(size: 12))
                                    .foregroundColor(theme.accent)
                                    .padding(.horizontal, DesignToken.Spacing.space2)
                                    .padding(.vertical, 4)
                                    .background(
                                        RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                                            .fill(showCronHelp ? theme.accent.opacity(0.12) : Color.clear)
                                    )
                                }
                                .buttonStyle(PressableButtonStyle(pressedScale: 0.95))
                                .popover(isPresented: $showCronHelp, arrowEdge: .bottom) {
                                    CronHelpPopover { expression in
                                        withAnimation(DesignToken.Motion.selection) {
                                            cronExpression = expression
                                        }
                                        showCronHelp = false
                                    }
                                }
                            }

                            TextField("*/15 * * * *", text: $cronExpression)
                                .font(DesignToken.Typography.codeFont())
                                .padding(DesignToken.Spacing.space3)
                                .background(theme.surfacePrimary)
                                .clipShape(RoundedRectangle(cornerRadius: DesignToken.Radius.sm))
                                .overlay(
                                    RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                                        .stroke(theme.borderSubtle, lineWidth: 1)
                                )

                            if !cronExpression.isEmpty {
                                Text(cronHumanDescription)
                                    .font(DesignToken.Typography.uiFont(size: 12))
                                    .foregroundColor(theme.textTertiary)
                            }
                        }
                    }

                    SectionHeader("高级设置", icon: "slider.horizontal.3")

                    DisclosureGroup(isExpanded: $showAdvanced) {
                        VStack(spacing: DesignToken.Spacing.space4) {
                            FormField(label: "超时时间（秒）", text: $timeoutSeconds, placeholder: "300", required: false)
                            FormField(label: "失败重试次数", text: $retryCount, placeholder: "0", required: false)
                            FormField(label: "重试间隔（秒）", text: $retryInterval, placeholder: "60", required: false)
                        }
                        .padding(.top, DesignToken.Spacing.space3)
                    } label: {
                        Text("展开高级设置")
                            .font(DesignToken.Typography.uiFont(size: 14))
                            .foregroundColor(theme.accent)
                    }
                    .tint(theme.accent)

                    Toggle(isOn: $enabled) {
                        HStack(spacing: DesignToken.Spacing.space2) {
                            Image(systemName: enabled ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(enabled ? DesignToken.Colors.statusSuccess : theme.textTertiary)
                            Text("创建后立即启用")
                                .font(DesignToken.Typography.uiFont(size: 14))
                                .foregroundColor(theme.textPrimary)
                        }
                    }
                    .tint(theme.accent)
                    .padding(.top, DesignToken.Spacing.space2)
                }
                .padding(DesignToken.Spacing.space6)
            }
            .background(theme.background)
            .navigationTitle(isEdit ? "编辑任务" : "新建任务")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                    .foregroundColor(theme.textSecondary)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button(isEdit ? "保存" : "创建") {
                        saveTask()
                    }
                    .foregroundColor(isValid ? DesignToken.Colors.statusRunning : theme.textTertiary)
                    .disabled(!isValid)
                }
            }
        }
        .onAppear {
            loadTaskData()
        }
    }

    private var cronHumanDescription: String {
        let parts = cronExpression.split(separator: " ")
        guard parts.count == 5 else { return "无效的 cron 表达式" }

        let minute = String(parts[0])
        let hour = String(parts[1])
        let weekday = String(parts[4])

        var description = ""

        if minute.starts(with: "*/") {
            let interval = minute.dropFirst(2)
            description = "每\(interval)分钟"
        }

        if hour != "*" {
            if hour.starts(with: "*/") {
                let interval = hour.dropFirst(2)
                description += "每\(interval)小时"
            } else {
                description += " \(hour)点"
            }
        }

        if weekday != "*" {
            let weekdays = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
            if let w = Int(weekday), w >= 0 && w <= 6 {
                description += " \(weekdays[w])"
            }
        }

        return description.isEmpty ? "定时执行" : description
    }

    private func loadTaskData() {
        guard let task = editingTask else { return }
        name = task.name
        description = task.description ?? ""
        taskType = task.type
        command = task.command ?? ""
        scriptInterpreter = task.scriptInterpreter ?? "bash"
        url = task.url ?? ""
        method = task.method ?? "GET"
        headers = task.headers?.map { "\($0.key): \($0.value)" }.joined(separator: "\n") ?? ""
        taskBody = task.body ?? ""
        trigger = task.trigger
        cronExpression = task.cronExpression ?? "*/15 * * * *"
        enabled = task.enabled
        timeoutSeconds = "\(task.timeoutSeconds)"
        retryCount = "\(task.retryCount)"
        retryInterval = "\(task.retryInterval)"
    }

    private func saveTask() {
        var task = editingTask ?? TaskModel(
            name: "",
            type: taskType,
            trigger: trigger
        )

        task.name = name.trimmingCharacters(in: .whitespaces)
        task.description = description.isEmpty ? nil : description
        task.type = taskType
        task.command = taskType != .http ? command : nil
        // 解释器选择器仅对 Shell 显示（默认 "bash"）；Python 固定 python3，执行引擎兜底处理历史数据
        task.scriptInterpreter = taskType == .python ? "python3" : scriptInterpreter
        task.url = taskType == .http ? url : nil
        task.method = taskType == .http ? method : nil
        task.headers = taskType == .http && !headers.isEmpty ?
            headers.split(separator: "\n").reduce(into: [String: String]()) { dict, line in
                let parts = line.split(separator: ":", maxSplits: 1)
                if parts.count == 2 {
                    dict[String(parts[0]).trimmingCharacters(in: .whitespaces)] = String(parts[1]).trimmingCharacters(in: .whitespaces)
                }
            } : nil
        task.body = taskType == .http ? (taskBody.isEmpty ? nil : taskBody) : nil
        task.trigger = trigger
        task.cronExpression = trigger == .cron ? cronExpression : nil
        task.enabled = enabled
        task.timeoutSeconds = Int(timeoutSeconds) ?? 300
        task.retryCount = Int(retryCount) ?? 0
        task.retryInterval = Int(retryInterval) ?? 60

        if isEdit {
            viewModel.updateTask(task)
        } else {
            viewModel.createTask(task)
        }

        dismiss()
    }
}

struct TaskTypeSelector: View {
    let type: TaskType
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.themeColors) var theme

    var body: some View {
        Button(action: action) {
            VStack(spacing: DesignToken.Spacing.space2) {
                Image(systemName: type.icon)
                    .font(.system(size: 24))
                Text(type.displayName)
                    .font(DesignToken.Typography.uiFont(size: 13, weight: .medium))
            }
            .foregroundColor(isSelected ? type.color : (isHovered ? theme.textPrimary : theme.textSecondary))
            .padding(DesignToken.Spacing.space4)
            .frame(maxWidth: .infinity)
            .scaleEffect(isHovered && !isSelected ? 1.02 : 1)
            .background(
                RoundedRectangle(cornerRadius: DesignToken.Radius.lg)
                    .fill(isSelected ? type.color.opacity(0.15) : (isHovered ? theme.surfaceSecondary.opacity(0.6) : theme.surfacePrimary.opacity(0.6)))
            )
            .liquidGlassCard(interactive: !isSelected)
            .overlay {
                RoundedRectangle(cornerRadius: DesignToken.Radius.lg)
                    .stroke(isSelected ? type.color : theme.borderSubtle, lineWidth: isSelected ? 2 : 1)
            }
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { hovering in
            withAnimation(DesignToken.Motion.hover) {
                isHovered = hovering
            }
        }
    }
}

struct TriggerTypeSelector: View {
    let type: TriggerType
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.themeColors) var theme

    var body: some View {
        Button(action: action) {
            HStack(spacing: DesignToken.Spacing.space2) {
                Image(systemName: type.icon)
                    .font(.system(size: 16))
                Text(type.displayName)
                    .font(DesignToken.Typography.uiFont(size: 14, weight: .medium))
            }
            .foregroundColor(isSelected ? theme.accent : (isHovered ? theme.textPrimary : theme.textSecondary))
            .padding(.horizontal, DesignToken.Spacing.space4)
            .padding(.vertical, DesignToken.Spacing.space3)
            .scaleEffect(isHovered && !isSelected ? 1.02 : 1)
            .background(isSelected ? theme.accent.opacity(0.12) : (isHovered ? theme.surfaceSecondary.opacity(0.6) : theme.surfacePrimary.opacity(0.6)))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(isSelected ? theme.accent : theme.borderSubtle, lineWidth: isSelected ? 2 : 1)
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

struct FormField: View {
    let label: String
    @Binding var text: String
    let placeholder: String
    var required: Bool = false
    var isCode: Bool = false
    var isMultiline: Bool = false
    @Environment(\.themeColors) var theme

    var body: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
            HStack(spacing: DesignToken.Spacing.space1) {
                Text(label)
                    .font(DesignToken.Typography.uiFont(size: 14))
                    .foregroundColor(theme.textSecondary)
                if required {
                    Text("*")
                        .foregroundColor(DesignToken.Colors.statusFailed)
                }
            }

            if isMultiline {
                TextEditor(text: $text)
                    .font(isCode ? DesignToken.Typography.codeFont() : DesignToken.Typography.uiFont(size: 14))
                    .foregroundColor(theme.textPrimary)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 80)
                    .padding(DesignToken.Spacing.space3)
                    .background(theme.surfacePrimary)
                    .clipShape(RoundedRectangle(cornerRadius: DesignToken.Radius.sm))
                    .overlay(
                        RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                            .stroke(theme.borderSubtle, lineWidth: 1)
                    )
            } else {
                TextField(placeholder, text: $text)
                    .font(isCode ? DesignToken.Typography.codeFont() : DesignToken.Typography.uiFont(size: 14))
                    .foregroundColor(theme.textPrimary)
                    .textFieldStyle(.plain)
                    .padding(DesignToken.Spacing.space3)
                    .background(theme.surfacePrimary)
                    .clipShape(RoundedRectangle(cornerRadius: DesignToken.Radius.sm))
                    .overlay(
                        RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                            .stroke(theme.borderSubtle, lineWidth: 1)
                    )
            }
        }
    }
}

struct PickerFormField: View {
    let label: String
    @Binding var selection: String
    let options: [String]
    @Environment(\.themeColors) var theme

    var body: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
            Text(label)
                .font(DesignToken.Typography.uiFont(size: 14))
                .foregroundColor(theme.textSecondary)

            Menu {
                ForEach(options, id: \.self) { option in
                    Button(option) {
                        selection = option
                    }
                }
            } label: {
                HStack {
                    Text(selection)
                        .font(DesignToken.Typography.uiFont(size: 14))
                        .foregroundColor(theme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textTertiary)
                }
                .padding(DesignToken.Spacing.space3)
                .background(theme.surfacePrimary)
                .clipShape(RoundedRectangle(cornerRadius: DesignToken.Radius.sm))
                .overlay(
                    RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                        .stroke(theme.borderSubtle, lineWidth: 1)
                )
            }
            .menuStyle(.borderlessButton)
        }
    }
}

/// Reference popover for the cron expression field — click a row to fill it in.
struct CronHelpPopover: View {
    let onSelect: (String) -> Void
    @Environment(\.themeColors) var theme

    private let examples: [(String, String)] = [
        ("*/15 * * * *", "每 15 分钟"),
        ("0 * * * *", "每小时整点"),
        ("0 */2 * * *", "每 2 小时"),
        ("0 9 * * *", "每天 9:00"),
        ("0 9 * * 1-5", "工作日 9:00"),
        ("30 18 * * 0", "每周日 18:30"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
            Text("常用 Cron 表达式")
                .font(DesignToken.Typography.uiFont(size: 13, weight: .semibold))
                .foregroundColor(theme.textPrimary)

            Text("格式：分 时 日 月 周，点击示例直接填入")
                .font(DesignToken.Typography.uiFont(size: 11))
                .foregroundColor(theme.textTertiary)

            Divider().background(theme.borderSubtle)

            ForEach(examples, id: \.0) { example in
                CronExampleRow(expression: example.0, description: example.1) {
                    onSelect(example.0)
                }
            }
        }
        .padding(DesignToken.Spacing.space4)
        .frame(width: 240)
    }
}

struct CronExampleRow: View {
    let expression: String
    let description: String
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.themeColors) var theme

    var body: some View {
        Button(action: action) {
            HStack {
                Text(expression)
                    .font(DesignToken.Typography.codeFont(size: 12))
                    .foregroundColor(theme.textPrimary)
                Spacer()
                Text(description)
                    .font(DesignToken.Typography.uiFont(size: 12))
                    .foregroundColor(theme.textSecondary)
            }
            .padding(.horizontal, DesignToken.Spacing.space2)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                    .fill(isHovered ? theme.accent.opacity(0.1) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.98))
        .onHover { hovering in
            withAnimation(DesignToken.Motion.hover) {
                isHovered = hovering
            }
        }
    }
}

struct CodeEditor: View {
    @Binding var text: String
    let placeholder: String
    @Environment(\.themeColors) var theme

    var body: some View {
        ZStack(alignment: .topLeading) {
            if text.isEmpty {
                Text(placeholder)
                    .font(DesignToken.Typography.codeFont())
                    .foregroundColor(theme.textTertiary)
                    .padding(DesignToken.Spacing.space3)
            }

            TextEditor(text: $text)
                .font(DesignToken.Typography.codeFont())
                .foregroundColor(theme.textPrimary)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 120)
                .padding(DesignToken.Spacing.space3)
        }
        .background(Color.black.opacity(0.25))
        .clipShape(RoundedRectangle(cornerRadius: DesignToken.Radius.sm))
        .overlay(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .stroke(theme.borderSubtle, lineWidth: 1)
        )
    }
}
