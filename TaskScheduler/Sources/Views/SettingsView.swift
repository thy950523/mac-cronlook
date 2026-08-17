import SwiftUI

// MARK: - Settings View

struct SettingsView: View {
    @Bindable var themeManager: ThemeManager
    @State private var settings = AppSettings()
    @Environment(\.themeColors) var theme

    var body: some View {
        VStack(spacing: 0) {
            // Header
            PageHeader("设置", themeManager: themeManager)
                .padding(.horizontal, DesignToken.Spacing.space5)
                .padding(.top, DesignToken.Spacing.space4)
                .padding(.bottom, DesignToken.Spacing.space4)

            ScrollView {
                VStack(alignment: .leading, spacing: DesignToken.Spacing.space6) {
                    // Execution Engine
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                        SectionHeader("执行引擎", icon: "gearshape.2")

                        VStack(spacing: 0) {
                            SettingsRow(
                                title: "并发控制",
                                trailing: {
                                    Text("拒绝（等待上一个完成）")
                                        .font(DesignToken.Typography.uiFont(size: 13))
                                        .foregroundColor(theme.textSecondary)
                                }
                            )
                            Divider().background(theme.borderSubtle)
                            SettingsRow(
                                title: "默认超时时间",
                                trailing: {
                                    Text("300 秒")
                                        .font(DesignToken.Typography.uiFont(size: 14))
                                        .foregroundColor(theme.textSecondary)
                                }
                            )
                        }
                        .liquidGlassCard()
                    }

                    // Notifications
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                        SectionHeader("通知", icon: "bell")

                        VStack(spacing: 0) {
                            SettingsToggleRow(
                                title: "任务执行失败时发送通知",
                                isOn: $settings.notifyOnFailure
                            )
                            Divider().background(theme.borderSubtle)
                            SettingsToggleRow(
                                title: "任务执行成功时发送通知",
                                isOn: $settings.notifyOnSuccess
                            )
                            Divider().background(theme.borderSubtle)
                            SettingsToggleRow(
                                title: "定时任务错过时发送通知",
                                isOn: $settings.notifyOnMissedCron
                            )                        }
                        .liquidGlassCard()
                    }

                    // Data Retention
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                        SectionHeader("数据保留", icon: "clock.arrow.circlepath")

                        VStack(spacing: 0) {
                            SettingsRow(
                                title: "执行历史保留天数",
                                trailing: {
                                    HStack(spacing: 4) {
                                        TextField("", value: $settings.historyRetentionDays, format: .number)
                                            .textFieldStyle(.plain)
                                            .font(DesignToken.Typography.codeFont())
                                            .foregroundColor(theme.textPrimary)
                                            .frame(width: 50)
                                            .multilineTextAlignment(.trailing)
                                        Text("天")
                                            .font(DesignToken.Typography.uiFont(size: 14))
                                            .foregroundColor(theme.textSecondary)
                                    }
                                }
                            )
                            Divider().background(theme.borderSubtle)
                            SettingsRow(
                                title: "启动时自动清理过期记录",
                                trailing: {
                                    Toggle("", isOn: $settings.autoCleanupOnLaunch)
                                        .tint(theme.accent)
                                        .accessibilityLabel("启动时自动清理过期记录")
                                }
                            )
                        }
                        .liquidGlassCard()
                    }

                    // MCP Service
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                        SectionHeader("MCP 服务", icon: "server.rack")

                        VStack(spacing: 0) {
                            SettingsRow(
                                title: "服务状态",
                                trailing: {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(DesignToken.Colors.statusSuccess)
                                            .frame(width: 8, height: 8)
                                            .shadow(color: DesignToken.Colors.statusSuccess.opacity(0.6), radius: 4)
                                        Text("运行中")
                                            .font(DesignToken.Typography.uiFont(size: 14, weight: .medium))
                                            .foregroundColor(DesignToken.Colors.statusSuccess)
                                    }
                                }
                            )
                            Divider().background(theme.borderSubtle)
                            SettingsRow(
                                title: "通信方式",
                                trailing: {
                                    Text("stdio（本地通信）")
                                        .font(DesignToken.Typography.uiFont(size: 14))
                                        .foregroundColor(theme.textSecondary)
                                }
                            )
                            Divider().background(theme.borderSubtle)
                            SettingsRow(
                                title: "已连接客户端",
                                trailing: {
                                    Text("2")
                                        .font(DesignToken.Typography.uiFont(size: 14))
                                        .foregroundColor(theme.textSecondary)
                                }
                            )
                        }
                        .liquidGlassCard()
                    }

                    // About
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                        SectionHeader("关于", icon: "info.circle")

                        VStack(spacing: 0) {
                            SettingsRow(
                                title: "版本",
                                trailing: {
                                    Text("1.0.0")
                                        .font(DesignToken.Typography.uiFont(size: 14))
                                        .foregroundColor(theme.textSecondary)
                                }
                            )
                        }
                        .liquidGlassCard()
                    }
                }
                .padding(.horizontal, DesignToken.Spacing.space6)
                .padding(.bottom, DesignToken.Spacing.space6)
            }
        }
        .background(theme.background)
    }
}

struct SettingsRow<Trailing: View>: View {
    let title: String
    @ViewBuilder let trailing: () -> Trailing
    @Environment(\.themeColors) var theme

    var body: some View {
        HStack {
            Text(title)
                .font(DesignToken.Typography.uiFont(size: 14))
                .foregroundColor(theme.textPrimary)

            Spacer()

            trailing()
        }
        .padding(.horizontal, DesignToken.Spacing.space4)
        .padding(.vertical, DesignToken.Spacing.space3 + 2)
    }
}

struct SettingsToggleRow: View {
    let title: String
    @Binding var isOn: Bool
    @Environment(\.themeColors) var theme

    var body: some View {
        HStack {
            Text(title)
                .font(DesignToken.Typography.uiFont(size: 14))
                .foregroundColor(theme.textPrimary)

            Spacer()

            Toggle("", isOn: $isOn)
                .tint(theme.accent)
                .accessibilityLabel(title)
        }
        .padding(.horizontal, DesignToken.Spacing.space4)
        .padding(.vertical, DesignToken.Spacing.space3 + 2)
    }
}
