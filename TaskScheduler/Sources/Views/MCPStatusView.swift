import SwiftUI

// MARK: - MCP Status View

struct MCPStatusView: View {
    @Bindable var themeManager: ThemeManager
    @Environment(\.themeColors) var theme

    let methods = [
        ("mcp_task_create", "注册新任务", "name, type, command", "{ taskId, status }"),
        ("mcp_task_list", "获取任务列表", "—", "{ tasks: [...] }"),
        ("mcp_task_get", "获取任务详情", "taskId", "{ task, executions }"),
        ("mcp_task_update", "更新任务", "taskId, ...updates", "{ status }"),
        ("mcp_task_delete", "删除任务", "taskId", "{ status }"),
        ("mcp_task_run", "触发执行", "taskId", "{ executionId, status }"),
        ("mcp_execution_get", "获取执行状态", "executionId", "{ execution }"),
        ("mcp_execution_list", "获取执行历史", "taskId, limit", "{ executions }"),
        ("mcp_quick_run", "快捷执行", "name, command", "{ executionId, output, status }"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignToken.Spacing.space6) {
                // Header
                HStack {
                    Text("MCP 接口")
                        .font(DesignToken.Typography.uiFont(size: 28, weight: .bold))
                        .foregroundColor(theme.textPrimary)

                    Spacer()

                    ThemeToggleButton(isDarkMode: $themeManager.isDarkMode)
                }
                .liquidGlassNavigationBar(height: 60)
                .padding(.horizontal, DesignToken.Spacing.space6)
                .padding(.vertical, DesignToken.Spacing.space4)

                VStack(alignment: .leading, spacing: DesignToken.Spacing.space6) {
                    // Agent Integration
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                        SectionHeader("Agent 接入配置", icon: "person.badge.plus")

                        VStack(spacing: 0) {
                            HStack {
                                Text("配置文件")
                                    .font(DesignToken.Typography.uiFont(size: 14))
                                    .foregroundColor(theme.textSecondary)
                                    .frame(width: 100, alignment: .leading)

                                Text("在 Claude Code 配置文件中添加：")
                                    .font(DesignToken.Typography.uiFont(size: 14))
                                    .foregroundColor(theme.textPrimary)

                                Spacer()
                            }
                            .padding(.horizontal, DesignToken.Spacing.space4)
                            .padding(.vertical, DesignToken.Spacing.space3)

                            CodeBlock(
                                code: """
                                {
                                  "mcpServers": {
                                    "task-scheduler": {
                                      "command": "/path/to/TaskScheduler.app/Contents/MacOS/task-scheduler",
                                      "args": ["mcp"]
                                    }
                                  }
                                }
                                """,
                                language: "json"
                            )
                            .padding(.horizontal, DesignToken.Spacing.space4)
                            .padding(.bottom, DesignToken.Spacing.space4)
                        }
                        .liquidGlassCard()
                    }

                    // Available Methods
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                        SectionHeader("可用方法", icon: "list.bullet.rectangle")

                        VStack(spacing: 0) {
                            ForEach(Array(methods.enumerated()), id: \.offset) { index, method in
                                VStack(spacing: 0) {
                                    HStack(spacing: DesignToken.Spacing.space3) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(method.0)
                                                .font(DesignToken.Typography.codeFont(size: 13))
                                                .foregroundColor(DesignToken.Colors.statusRunning)

                                            Text(method.1)
                                                .font(DesignToken.Typography.uiFont(size: 12))
                                                .foregroundColor(theme.textSecondary)
                                        }

                                        Spacer()

                                        VStack(alignment: .trailing, spacing: 4) {
                                            Text("参数: \(method.2)")
                                                .font(DesignToken.Typography.uiFont(size: 11))
                                                .foregroundColor(theme.textTertiary)

                                            Text("返回: \(method.3)")
                                                .font(DesignToken.Typography.uiFont(size: 11))
                                                .foregroundColor(theme.textTertiary)
                                        }
                                    }
                                    .padding(DesignToken.Spacing.space3 + 2)
                                }

                                if index < methods.count - 1 {
                                    Divider().background(theme.borderSubtle)
                                }
                            }
                        }
                        .liquidGlassCard()
                    }

                    // Quick Run Example
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                        SectionHeader("快捷执行示例", icon: "bolt.fill")

                        CodeBlock(
                            code: """
                            // 一行命令创建一个并立刻执行的任务
                            mcp_quick_run({
                                name: "测试API",
                                command: "curl -s https://httpbin.org/get"
                            })
                            // → { executionId: "zzz", output: "...", status: "success" }
                            """,
                            language: "javascript"
                        )
                    }
                }
                .padding(.horizontal, DesignToken.Spacing.space6)
            }
        }
        .background(theme.background)
    }
}
