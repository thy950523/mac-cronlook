import SwiftUI
import AppKit

// MARK: - MCP Status View

struct MCPStatusView: View {
    @Bindable var viewModel: TaskSchedulerViewModel
    @Bindable var themeManager: ThemeManager
    @Environment(\.themeColors) var theme

    private var binaryPath: String {
        Bundle.main.executableURL?.path ?? "/path/to/TaskScheduler.app/Contents/MacOS/TaskScheduler"
    }

    private var configJSON: String {
        """
        {
          "mcpServers": {
            "task-scheduler": {
              "command": "\(binaryPath)",
              "args": ["mcp"]
            }
          }
        }
        """
    }

    private var claudeAddCommand: String {
        "claude mcp add task-scheduler -- \(binaryPath) mcp"
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            PageHeader("MCP 接口", themeManager: themeManager)
                .padding(.horizontal, DesignToken.Spacing.space5)
                .padding(.top, DesignToken.Spacing.space4)
                .padding(.bottom, DesignToken.Spacing.space4)

            ScrollView {
                VStack(alignment: .leading, spacing: DesignToken.Spacing.space6) {
                    serverStatusCard
                    integrationCard
                    activityCard
                    toolsCard
                }
                .padding(.horizontal, DesignToken.Spacing.space6)
                .padding(.bottom, DesignToken.Spacing.space6)
            }
        }
        .background(theme.background)
        .onAppear {
            viewModel.reloadMCPStats()
            viewModel.runMCPHealthCheck()
        }
    }

    // MARK: - 服务状态

    private var serverStatusCard: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
            SectionHeader("服务状态", icon: "stethoscope")

            VStack(spacing: 0) {
                HStack(spacing: DesignToken.Spacing.space3) {
                    healthIndicator

                    VStack(alignment: .leading, spacing: 4) {
                        Text(healthTitle)
                            .font(DesignToken.Typography.uiFont(size: 14, weight: .semibold))
                            .foregroundColor(theme.textPrimary)
                        Text(healthDetail)
                            .font(DesignToken.Typography.uiFont(size: 12))
                            .foregroundColor(theme.textTertiary)
                    }

                    Spacer()

                    SecondaryButton("重新检测") {
                        viewModel.runMCPHealthCheck()
                    }
                }
                .padding(DesignToken.Spacing.space4)

                Divider().background(theme.borderSubtle)

                HStack {
                    Text("二进制路径")
                        .font(DesignToken.Typography.uiFont(size: 12))
                        .foregroundColor(theme.textSecondary)
                    Spacer()
                    Text(binaryPath)
                        .font(DesignToken.Typography.codeFont(size: 11))
                        .foregroundColor(theme.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(binaryPath)
                }
                .padding(.horizontal, DesignToken.Spacing.space4)
                .padding(.vertical, DesignToken.Spacing.space3)
            }
            .liquidGlassCard()
        }
    }

    @ViewBuilder
    private var healthIndicator: some View {
        switch viewModel.mcpHealth {
        case .ok:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 24))
                .foregroundColor(DesignToken.Colors.statusSuccess)
        case .checking:
            ProgressView()
                .controlSize(.small)
                .frame(width: 24, height: 24)
        case .failed:
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 24))
                .foregroundColor(DesignToken.Colors.statusFailed)
        case .idle:
            Image(systemName: "questionmark.circle")
                .font(.system(size: 24))
                .foregroundColor(theme.textTertiary)
        }
    }

    private var healthTitle: String {
        switch viewModel.mcpHealth {
        case .ok: return "Server 可用"
        case .checking: return "检测中…"
        case .failed: return "Server 不可用"
        case .idle: return "尚未检测"
        }
    }

    private var healthDetail: String {
        switch viewModel.mcpHealth {
        case .ok(let version): return "自检通过 · 协议版本 \(version) · 9 个工具就绪"
        case .checking: return "正在以 mcp 模式拉起本机 server 做握手"
        case .failed(let reason): return reason
        case .idle: return "进入本页或点击\"重新检测\"开始自检"
        }
    }

    // MARK: - 接入配置

    private var integrationCard: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
            SectionHeader("Agent 接入配置", icon: "person.badge.plus")

            VStack(alignment: .leading, spacing: DesignToken.Spacing.space4) {
                VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
                    Text("通用 JSON（Claude Desktop 等）")
                        .font(DesignToken.Typography.uiFont(size: 12))
                        .foregroundColor(theme.textSecondary)
                    CopyableCodeBlock(code: configJSON, language: "json")
                }

                VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
                    Text("Claude Code 一条命令")
                        .font(DesignToken.Typography.uiFont(size: 12))
                        .foregroundColor(theme.textSecondary)
                    CopyableCodeBlock(code: claudeAddCommand, language: nil)
                }
            }
        }
    }

    // MARK: - MCP 活动

    private var activityCard: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
            SectionHeader("MCP 活动", icon: "chart.bar")

            VStack(spacing: 0) {
                HStack {
                    Text("通过 MCP 触发的执行")
                        .font(DesignToken.Typography.uiFont(size: 13))
                        .foregroundColor(theme.textSecondary)
                    Spacer()
                    Text("共 \(viewModel.mcpExecutionCount) 次")
                        .font(DesignToken.Typography.uiFont(size: 13, weight: .semibold))
                        .foregroundColor(theme.textPrimary)
                }
                .padding(.horizontal, DesignToken.Spacing.space4)
                .padding(.vertical, DesignToken.Spacing.space3)

                if viewModel.mcpRecentExecutions.isEmpty {
                    Divider().background(theme.borderSubtle)
                    Text("还没有 agent 调用过——接入后在对话里让它 quick_run 试一下")
                        .font(DesignToken.Typography.uiFont(size: 12))
                        .foregroundColor(theme.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(DesignToken.Spacing.space4)
                } else {
                    ForEach(Array(viewModel.mcpRecentExecutions.enumerated()), id: \.element.id) { index, execution in
                        if index > 0 {
                            Divider().background(theme.borderSubtle)
                        }
                        HStack(spacing: DesignToken.Spacing.space3) {
                            StatusBadge(execution.status, compact: true)
                            Text(execution.taskName)
                                .font(DesignToken.Typography.uiFont(size: 13))
                                .foregroundColor(theme.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            if let started = execution.startedAt {
                                Text(Self.timeFormatter.string(from: started))
                                    .font(DesignToken.Typography.codeFont(size: 11))
                                    .foregroundColor(theme.textTertiary)
                            }
                        }
                        .padding(.horizontal, DesignToken.Spacing.space4)
                        .padding(.vertical, DesignToken.Spacing.space2)
                    }
                }
            }
            .liquidGlassCard()
        }
    }

    // MARK: - 工具目录

    private var toolsCard: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
            SectionHeader("可用工具（\(MCPServer.toolCatalog.count) 个）", icon: "list.bullet.rectangle")

            VStack(spacing: 0) {
                ForEach(Array(MCPServer.toolCatalog.enumerated()), id: \.element.name) { index, tool in
                    HStack(spacing: DesignToken.Spacing.space3) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(tool.name)
                                .font(DesignToken.Typography.codeFont(size: 13))
                                .foregroundColor(DesignToken.Colors.statusRunning)
                            Text(tool.description)
                                .font(DesignToken.Typography.uiFont(size: 12))
                                .foregroundColor(theme.textSecondary)
                        }
                        Spacer()
                        if !tool.required.isEmpty {
                            Text("必填: \(tool.required.joined(separator: ", "))")
                                .font(DesignToken.Typography.uiFont(size: 11))
                                .foregroundColor(theme.textTertiary)
                        }
                    }
                    .padding(DesignToken.Spacing.space3 + 2)

                    if index < MCPServer.toolCatalog.count - 1 {
                        Divider().background(theme.borderSubtle)
                    }
                }
            }
            .liquidGlassCard()

            Text("示例：让 agent 执行 quick_run({name: \"测试\", command: \"echo hi\"})，同步返回输出并记入历史")
                .font(DesignToken.Typography.uiFont(size: 12))
                .foregroundColor(theme.textTertiary)
        }
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        return formatter
    }()
}

// MARK: - 可复制的代码块

struct CopyableCodeBlock: View {
    let code: String
    let language: String?
    @State private var copied = false
    @Environment(\.themeColors) var theme

    var body: some View {
        ZStack(alignment: .topTrailing) {
            CodeBlock(code: code, language: language)

            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(code, forType: .string)
                withAnimation(DesignToken.Motion.hover) { copied = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    withAnimation(DesignToken.Motion.hover) { copied = false }
                }
            } label: {
                HStack(spacing: 3) {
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
                        .fill(theme.surfacePrimary.opacity(0.9))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                        .stroke(theme.borderSubtle, lineWidth: 1)
                )
            }
            .buttonStyle(PressableButtonStyle(pressedScale: 0.95))
            .padding(DesignToken.Spacing.space2)
        }
    }
}
