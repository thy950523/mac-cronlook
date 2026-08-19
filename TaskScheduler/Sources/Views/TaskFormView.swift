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
        ((trigger == .cron) ? cronParsed != nil : true)
    }

    private var cronParsed: CronExpression? {
        guard case .success(let cron) = CronExpression.parse(cronExpression) else { return nil }
        return cron
    }

    /// cron 输入的实时反馈：解析成功给中文描述，失败给错误原因
    private var cronFeedback: (text: String, isError: Bool)? {
        guard !cronExpression.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        switch CronExpression.parse(cronExpression) {
        case .success(let cron):
            return (cron.humanDescription, false)
        case .failure(let error):
            return (error.message, true)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // 表单头部：纸面 + 2px 墨线；标题用 overlay 绝对居中（两侧按钮宽度不等）
            HStack(spacing: DesignToken.Spacing.space3) {
                SecondaryButton("取消") {
                    dismiss()
                }

                Spacer()

                PrimaryButton(isEdit ? "保存" : "创建", icon: .check, disabled: !isValid) {
                    saveTask()
                }
            }
            .overlay {
                Text(isEdit ? "编辑任务" : "新建任务")
                    .font(DesignToken.Typography.uiFont(size: 16, weight: .bold))
                    .foregroundColor(DesignToken.Colors.ink)
                    .allowsHitTesting(false)
            }
            .padding(.horizontal, DesignToken.Spacing.space5)
            .padding(.vertical, DesignToken.Spacing.space4)
            .background(DesignToken.Colors.paper)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(DesignToken.Colors.line)
                    .frame(height: DesignToken.Line.border)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: DesignToken.Spacing.space6) {
                    SectionHeader("基础信息", icon: .info)

                    FormField(label: "任务名称", text: $name, placeholder: "输入任务名称", required: true)

                    FormField(label: "描述（可选）", text: $description, placeholder: "描述任务用途", required: false, isMultiline: true)

                    SectionHeader("任务类型", icon: .gear)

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
                        SectionHeader("脚本配置", icon: .terminal)

                        if taskType == .shell {
                            PickerFormField(label: "解释器", selection: $scriptInterpreter, options: ["bash", "sh", "zsh"])
                        }

                        VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
                            RequiredLabel("命令内容")
                            CodeEditor(text: $command, placeholder: "输入脚本命令...")
                        }
                    } else if taskType == .http {
                        SectionHeader("请求配置", icon: .globe)

                        FormField(label: "URL", text: $url, placeholder: "https://api.example.com/endpoint", required: true, isCode: true)

                        PickerFormField(label: "方法", selection: $method, options: ["GET", "POST", "PUT", "DELETE", "PATCH"])

                        FormField(label: "请求头（JSON）", text: $headers, placeholder: "{\"Content-Type\": \"application/json\"}", required: false, isCode: true, isMultiline: true)

                        FormField(label: "请求体", text: $taskBody, placeholder: "请求体内容", required: false, isCode: true, isMultiline: true)
                    }

                    SectionHeader("触发方式", icon: .clock)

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
                                RequiredLabel("Cron 表达式")

                                Spacer()

                                Button {
                                    showCronHelp.toggle()
                                } label: {
                                    HStack(spacing: 4) {
                                        SketchIcon(.question, size: 14, weight: 1.3)
                                        Text("帮助")
                                    }
                                    .font(DesignToken.Typography.uiFont(size: 12, weight: .medium))
                                    .foregroundColor(DesignToken.Colors.ink)
                                    .padding(.horizontal, DesignToken.Spacing.space2)
                                    .padding(.vertical, 4)
                                    .background(
                                        RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                                            .fill(showCronHelp ? DesignToken.Colors.blueHover : DesignToken.Colors.paper)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                                            .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin)
                                    )
                                }
                                .buttonStyle(InkFlatButtonStyle())
                                .popover(isPresented: $showCronHelp, arrowEdge: .bottom) {
                                    CronHelpPopover { expression in
                                        withAnimation(DesignToken.Motion.selection) {
                                            cronExpression = expression
                                        }
                                        showCronHelp = false
                                    }
                                }
                            }

                            CodeTextField(text: $cronExpression, placeholder: "*/15 * * * *")

                            if let feedback = cronFeedback {
                                Text(feedback.text)
                                    .font(DesignToken.Typography.uiFont(size: 12))
                                    .foregroundColor(feedback.isError ? DesignToken.Colors.rust : DesignToken.Colors.inkSoft)
                            }
                        }
                    }

                    SectionHeader("高级设置", icon: .sliders)

                    AdvancedDisclosure(isExpanded: $showAdvanced) {
                        VStack(spacing: DesignToken.Spacing.space4) {
                            FormField(label: "超时时间（秒）", text: $timeoutSeconds, placeholder: "300", required: false)
                            FormField(label: "失败重试次数", text: $retryCount, placeholder: "0", required: false)
                            FormField(label: "重试间隔（秒）", text: $retryInterval, placeholder: "60", required: false)
                        }
                    }

                    HStack(spacing: DesignToken.Spacing.space3) {
                        InkToggle(isOn: $enabled)
                        Text("创建后立即启用")
                            .font(DesignToken.Typography.uiFont(size: 14))
                            .foregroundColor(DesignToken.Colors.ink)
                    }
                    .padding(.top, DesignToken.Spacing.space2)
                }
                .padding(DesignToken.Spacing.space6)
            }
        }
        .frame(minWidth: 580, minHeight: 620)
        .background(DesignToken.Colors.paper)
        .onAppear {
            loadTaskData()
        }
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
        task.retryCount = min(max(Int(retryCount) ?? 0, 0), 3)
        task.retryInterval = max(Int(retryInterval) ?? 60, 1)

        if isEdit {
            viewModel.updateTask(task)
        } else {
            viewModel.createTask(task)
        }

        dismiss()
    }
}

// MARK: - 类型/触发选择器

/// 任务类型选择卡 — 选中 = 品牌蓝纸片 + 2px 墨框 + 硬阴影。
struct TaskTypeSelector: View {
    let type: TaskType
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: DesignToken.Spacing.space2) {
                SketchIcon(type.sketchIcon, size: 32)
                Text(type.displayName)
                    .font(DesignToken.Typography.uiFont(size: 13, weight: .medium))
            }
            .foregroundColor(DesignToken.Colors.ink)
            .padding(DesignToken.Spacing.space4)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: DesignToken.Radius.md)
                    .fill(fillColor)
                    .shadow(
                        color: DesignToken.Colors.inkShadow,
                        radius: 0,
                        x: isSelected ? DesignToken.HardShadow.press : 0,
                        y: isSelected ? DesignToken.HardShadow.press : 0
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: DesignToken.Radius.md)
                    .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.border)
            )
        }
        .buttonStyle(InkFlatButtonStyle())
        .onHover { hovering in
            withAnimation(DesignToken.Motion.hover) {
                isHovered = hovering
            }
        }
    }

    private var fillColor: Color {
        if isSelected { return DesignToken.Colors.blue }
        if isHovered { return DesignToken.Colors.blueHover }
        return DesignToken.Colors.paper
    }
}

/// 触发方式选择器 — 同样的纸片语言，横向布局。
struct TriggerTypeSelector: View {
    let type: TriggerType
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: DesignToken.Spacing.space2) {
                SketchIcon(type.sketchIcon, size: 20)
                Text(type.displayName)
                    .font(DesignToken.Typography.uiFont(size: 14, weight: .medium))
            }
            .foregroundColor(DesignToken.Colors.ink)
            .padding(.horizontal, DesignToken.Spacing.space4)
            .padding(.vertical, DesignToken.Spacing.space3)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                    .fill(fillColor)
                    .shadow(
                        color: DesignToken.Colors.inkShadow,
                        radius: 0,
                        x: isSelected ? DesignToken.HardShadow.press : 0,
                        y: isSelected ? DesignToken.HardShadow.press : 0
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                    .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.border)
            )
        }
        .buttonStyle(InkFlatButtonStyle())
        .onHover { hovering in
            withAnimation(DesignToken.Motion.hover) {
                isHovered = hovering
            }
        }
    }

    private var fillColor: Color {
        if isSelected { return DesignToken.Colors.blue }
        if isHovered { return DesignToken.Colors.blueHover }
        return DesignToken.Colors.paper
    }
}

// MARK: - 表单字段

/// 高级设置折叠 — 手绘折角章代替系统原生三角形 DisclosureGroup。
struct AdvancedDisclosure<Content: View>: View {
    @Binding var isExpanded: Bool
    @ViewBuilder let content: () -> Content
    @State private var isHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
            Button {
                withAnimation(DesignToken.Motion.expand) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: DesignToken.Spacing.space2) {
                    SketchIcon(.chevronDown, size: 14, weight: 1.3)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))

                    Text(isExpanded ? "收起高级设置" : "展开高级设置")
                        .font(DesignToken.Typography.uiFont(size: 14, weight: .medium))

                    Spacer()
                }
                .foregroundColor(DesignToken.Colors.ink)
                .padding(.horizontal, DesignToken.Spacing.space3)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                        .fill(isHovered || isExpanded ? DesignToken.Colors.blueHover : DesignToken.Colors.paper)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                        .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(InkFlatButtonStyle())
            .onHover { hovering in
                withAnimation(DesignToken.Motion.hover) {
                    isHovered = hovering
                }
            }
            .accessibilityAddTraits(isExpanded ? .isSelected : [])

            if isExpanded {
                content()
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}

/// 必填字段标签：名字 + 铁锈红星号
struct RequiredLabel: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        HStack(spacing: DesignToken.Spacing.space1) {
            Text(text)
                .font(DesignToken.Typography.uiFont(size: 14))
                .foregroundColor(DesignToken.Colors.inkSoft)
            Text("*")
                .font(DesignToken.Typography.uiFont(size: 14, weight: .bold))
                .foregroundColor(DesignToken.Colors.rust)
        }
    }
}

/// 墨框输入框底座 — 纸面 + 2px 墨框，聚焦染悬浮蓝。
struct InkFieldBackground: ViewModifier {
    var isFocused: Bool

    func body(content: Content) -> some View {
        content
            .padding(DesignToken.Spacing.space3)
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

struct FormField: View {
    let label: String
    @Binding var text: String
    let placeholder: String
    var required: Bool = false
    var isCode: Bool = false
    var isMultiline: Bool = false
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
            if required {
                RequiredLabel(label)
            } else {
                Text(label)
                    .font(DesignToken.Typography.uiFont(size: 14))
                    .foregroundColor(DesignToken.Colors.inkSoft)
            }

            if isMultiline {
                TextEditor(text: $text)
                    .font(isCode ? DesignToken.Typography.codeFont() : DesignToken.Typography.uiFont(size: 14))
                    .foregroundColor(DesignToken.Colors.ink)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 80)
                    .focused($isFocused)
                    .modifier(InkFieldBackground(isFocused: isFocused))
            } else {
                TextField(placeholder, text: $text)
                    .font(isCode ? DesignToken.Typography.codeFont() : DesignToken.Typography.uiFont(size: 14))
                    .foregroundColor(DesignToken.Colors.ink)
                    .textFieldStyle(.plain)
                    .focused($isFocused)
                    .modifier(InkFieldBackground(isFocused: isFocused))
            }
        }
    }
}

/// Cron 表达式输入 — 等宽字版墨框输入框。
struct CodeTextField: View {
    @Binding var text: String
    let placeholder: String
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(placeholder, text: $text)
            .font(DesignToken.Typography.codeFont())
            .foregroundColor(DesignToken.Colors.ink)
            .textFieldStyle(.plain)
            .focused($isFocused)
            .modifier(InkFieldBackground(isFocused: isFocused))
    }
}

struct PickerFormField: View {
    let label: String
    @Binding var selection: String
    let options: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
            Text(label)
                .font(DesignToken.Typography.uiFont(size: 14))
                .foregroundColor(DesignToken.Colors.inkSoft)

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
                        .foregroundColor(DesignToken.Colors.ink)
                    Spacer()
                    SketchIcon(.chevronDown, size: 14, weight: 1.3, color: DesignToken.Colors.inkSoft)
                }
                .padding(DesignToken.Spacing.space3)
                .background(
                    RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                        .fill(DesignToken.Colors.paper)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                        .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.border)
                )
            }
            .menuStyle(.borderlessButton)
        }
    }
}

/// Reference popover for the cron expression field — click a row to fill it in.
struct CronHelpPopover: View {
    let onSelect: (String) -> Void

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
                .font(DesignToken.Typography.uiFont(size: 13, weight: .bold))
                .foregroundColor(DesignToken.Colors.ink)

            Text("格式：分 时 日 月 周，点击示例直接填入")
                .font(DesignToken.Typography.uiFont(size: 11))
                .foregroundColor(DesignToken.Colors.inkFaint)

            Rectangle()
                .fill(DesignToken.Colors.divider)
                .frame(height: 1)

            ForEach(examples, id: \.0) { example in
                CronExampleRow(expression: example.0, description: example.1) {
                    onSelect(example.0)
                }
            }
        }
        .padding(DesignToken.Spacing.space4)
        .frame(width: 250)
        .background(DesignToken.Colors.paper)
    }
}

struct CronExampleRow: View {
    let expression: String
    let description: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack {
                Text(expression)
                    .font(DesignToken.Typography.codeFont(size: 12))
                    .foregroundColor(DesignToken.Colors.ink)
                Spacer()
                Text(description)
                    .font(DesignToken.Typography.uiFont(size: 12))
                    .foregroundColor(DesignToken.Colors.inkSoft)
            }
            .padding(.horizontal, DesignToken.Spacing.space2)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                    .fill(isHovered ? DesignToken.Colors.blueHover : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(InkFlatButtonStyle())
        .onHover { hovering in
            withAnimation(DesignToken.Motion.hover) {
                isHovered = hovering
            }
        }
    }
}

/// 命令编辑器 — 等宽字写在纸面上。
struct CodeEditor: View {
    @Binding var text: String
    let placeholder: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            if text.isEmpty {
                Text(placeholder)
                    .font(DesignToken.Typography.codeFont())
                    .foregroundColor(DesignToken.Colors.inkFaint)
                    .padding(DesignToken.Spacing.space3)
            }

            TextEditor(text: $text)
                .font(DesignToken.Typography.codeFont())
                .foregroundColor(DesignToken.Colors.ink)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 120)
                .padding(DesignToken.Spacing.space3)
        }
        .background(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .fill(DesignToken.Colors.paper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.border)
        )
    }
}
