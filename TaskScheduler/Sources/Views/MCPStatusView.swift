import SwiftUI
import AppKit

// MARK: - MCP Status View

struct MCPStatusView: View {
    @Bindable var viewModel: TaskSchedulerViewModel

    private var binaryPath: String {
        Bundle.main.executableURL?.path ?? "/path/to/CronRelay.app/Contents/MacOS/CronRelay"
    }

    private var configJSON: String {
        """
        {
          "mcpServers": {
            "cron-relay": {
              "command": "\(binaryPath)",
              "args": ["mcp"]
            }
          }
        }
        """
    }

    private var claudeAddCommand: String {
        "claude mcp add cron-relay -- \(binaryPath) mcp"
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            PageHeader("MCP 接口", icon: .server)

            ScrollView {
                VStack(alignment: .leading, spacing: DesignToken.Spacing.space6) {
                    serverStatusCard
                    integrationCard
                    activityCard
                    toolsCard
                }
                .padding(.horizontal, DesignToken.Spacing.space6)
                .padding(.vertical, DesignToken.Spacing.space6)
            }
        }
        .background(DesignToken.Colors.paper)
        .onAppear {
            viewModel.reloadMCPStats()
            viewModel.runMCPHealthCheck()
        }
    }

    // MARK: - 服务状态

    private var serverStatusCard: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
            SectionHeader("服务状态", icon: .pulse)

            VStack(spacing: 0) {
                HStack(spacing: DesignToken.Spacing.space3) {
                    healthIndicator

                    VStack(alignment: .leading, spacing: 4) {
                        Text(healthTitle)
                            .font(DesignToken.Typography.uiFont(size: 14, weight: .bold))
                            .foregroundColor(DesignToken.Colors.ink)
                        Text(healthDetail)
                            .font(DesignToken.Typography.uiFont(size: 12))
                            .foregroundColor(DesignToken.Colors.inkSoft)
                    }

                    Spacer()

                    SecondaryButton("重新检测", icon: .refresh) {
                        viewModel.runMCPHealthCheck()
                    }
                }
                .padding(DesignToken.Spacing.space4)

                Rectangle()
                    .fill(DesignToken.Colors.divider)
                    .frame(height: 1)
                    .padding(.horizontal, DesignToken.Spacing.space3)

                HStack {
                    Text("二进制路径")
                        .font(DesignToken.Typography.uiFont(size: 12))
                        .foregroundColor(DesignToken.Colors.inkSoft)
                    Spacer()
                    Text(binaryPath)
                        .font(DesignToken.Typography.codeFont(size: 11))
                        .foregroundColor(DesignToken.Colors.inkFaint)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(binaryPath)
                }
                .padding(.horizontal, DesignToken.Spacing.space4)
                .padding(.vertical, DesignToken.Spacing.space3)
            }
            .inkCard(lift: DesignToken.HardShadow.float)
        }
    }

    @ViewBuilder
    private var healthIndicator: some View {
        switch viewModel.mcpHealth {
        case .ok:
            SketchIcon(.check, size: 30, weight: 2.4, color: DesignToken.Colors.green)
                .padding(5)
                .background(Circle().fill(DesignToken.Colors.paper))
                .overlay(Circle().stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin))
        case .checking:
            ProgressView()
                .controlSize(.small)
                .frame(width: 36, height: 36)
                .background(Circle().fill(DesignToken.Colors.paper))
                .overlay(Circle().stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin))
        case .failed:
            SketchIcon(.xmark, size: 30, weight: 2.0, color: DesignToken.Colors.rust)
                .padding(5)
                .background(Circle().fill(DesignToken.Colors.paper))
                .overlay(Circle().stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin))
        case .idle:
            SketchIcon(.question, size: 30, weight: 2.0, color: DesignToken.Colors.inkFaint)
                .padding(5)
                .background(Circle().fill(DesignToken.Colors.paper))
                .overlay(Circle().stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin))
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
            SectionHeader("Agent 接入配置", icon: .plug)

            VStack(alignment: .leading, spacing: DesignToken.Spacing.space4) {
                VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
                    Text("通用 JSON（Claude Desktop 等）")
                        .font(DesignToken.Typography.uiFont(size: 12))
                        .foregroundColor(DesignToken.Colors.inkSoft)
                    CodeBlock(code: configJSON, language: "json")
                }

                VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
                    Text("Claude Code 一条命令")
                        .font(DesignToken.Typography.uiFont(size: 12))
                        .foregroundColor(DesignToken.Colors.inkSoft)
                    CodeBlock(code: claudeAddCommand, language: nil)
                }
            }
        }
    }

    // MARK: - MCP 活动

    private var activityCard: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
            SectionHeader("MCP 活动", icon: .chart)

            VStack(spacing: 0) {
                HStack {
                    Text("通过 MCP 触发的执行")
                        .font(DesignToken.Typography.uiFont(size: 13))
                        .foregroundColor(DesignToken.Colors.inkSoft)
                    Spacer()
                    Text("共 \(viewModel.mcpExecutionCount) 次")
                        .font(DesignToken.Typography.uiFont(size: 13, weight: .bold))
                        .foregroundColor(DesignToken.Colors.ink)
                }
                .padding(.horizontal, DesignToken.Spacing.space4)
                .padding(.vertical, DesignToken.Spacing.space3)

                if viewModel.mcpRecentExecutions.isEmpty {
                    Rectangle()
                        .fill(DesignToken.Colors.divider)
                        .frame(height: 1)
                        .padding(.horizontal, DesignToken.Spacing.space3)
                    Text("还没有 agent 调用过——接入后在对话里让它 quick_run 试一下")
                        .font(DesignToken.Typography.uiFont(size: 12))
                        .foregroundColor(DesignToken.Colors.inkFaint)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(DesignToken.Spacing.space4)
                } else {
                    ForEach(Array(viewModel.mcpRecentExecutions.enumerated()), id: \.element.id) { index, execution in
                        if index > 0 {
                            Rectangle()
                                .fill(DesignToken.Colors.divider)
                                .frame(height: 1)
                                .padding(.horizontal, DesignToken.Spacing.space3)
                        }
                        HStack(spacing: DesignToken.Spacing.space3) {
                            StatusBadge(execution.status, compact: true)
                            Text(execution.taskName)
                                .font(DesignToken.Typography.uiFont(size: 13))
                                .foregroundColor(DesignToken.Colors.ink)
                                .lineLimit(1)
                            Spacer()
                            if let started = execution.startedAt {
                                Text(Self.timeFormatter.string(from: started))
                                    .font(DesignToken.Typography.codeFont(size: 11))
                                    .foregroundColor(DesignToken.Colors.inkFaint)
                            }
                        }
                        .padding(.horizontal, DesignToken.Spacing.space4)
                        .padding(.vertical, DesignToken.Spacing.space2)
                    }
                }
            }
            .inkCard()
        }
    }

    // MARK: - 工具目录

    private var toolsCard: some View {
        VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
            SectionHeader("可用工具（\(MCPServer.toolCatalog.count) 个）", icon: .list)

            VStack(spacing: 0) {
                ForEach(Array(MCPServer.toolCatalog.enumerated()), id: \.element.name) { index, tool in
                    HStack(spacing: DesignToken.Spacing.space3) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(tool.name)
                                .font(DesignToken.Typography.codeFont(size: 13))
                                .foregroundColor(DesignToken.Colors.ink)
                            Text(tool.description)
                                .font(DesignToken.Typography.uiFont(size: 12))
                                .foregroundColor(DesignToken.Colors.inkSoft)
                        }
                        Spacer()
                        if !tool.required.isEmpty {
                            Text("必填: \(tool.required.joined(separator: ", "))")
                                .font(DesignToken.Typography.uiFont(size: 11))
                                .foregroundColor(DesignToken.Colors.inkFaint)
                        }
                    }
                    .padding(DesignToken.Spacing.space3 + 2)

                    if index < MCPServer.toolCatalog.count - 1 {
                        Rectangle()
                            .fill(DesignToken.Colors.divider)
                            .frame(height: 1)
                            .padding(.horizontal, DesignToken.Spacing.space3)
                    }
                }
            }
            .inkCard()

            Text("示例：让 agent 执行 quick_run({name: \"测试\", command: \"echo hi\"})，同步返回输出并记入历史")
                .font(DesignToken.Typography.uiFont(size: 12))
                .foregroundColor(DesignToken.Colors.inkFaint)
        }
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        return formatter
    }()
}
