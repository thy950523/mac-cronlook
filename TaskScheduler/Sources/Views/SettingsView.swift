import SwiftUI

// MARK: - Settings View

struct SettingsView: View {
    @State private var settings = AppSettings()

    var body: some View {
        VStack(spacing: 0) {
            // Header
            PageHeader("设置", icon: .sliders)

            ScrollView {
                VStack(alignment: .leading, spacing: DesignToken.Spacing.space6) {
                    // Execution Engine
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                        SectionHeader("执行引擎", icon: .gear)

                        VStack(spacing: 0) {
                            SettingsRow(
                                title: "并发控制",
                                trailing: {
                                    Text("拒绝（等待上一个完成）")
                                        .font(DesignToken.Typography.uiFont(size: 13))
                                        .foregroundColor(DesignToken.Colors.inkSoft)
                                }
                            )
                            SettingsDivider()
                            SettingsRow(
                                title: "默认超时时间",
                                trailing: {
                                    Text("300 秒")
                                        .font(DesignToken.Typography.uiFont(size: 14))
                                        .foregroundColor(DesignToken.Colors.inkSoft)
                                }
                            )
                        }
                        .inkCard()
                    }

                    // Notifications
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                        SectionHeader("通知", icon: .bell)

                        VStack(spacing: 0) {
                            SettingsToggleRow(
                                title: "任务执行失败时发送通知",
                                isOn: $settings.notifyOnFailure
                            )
                            SettingsDivider()
                            SettingsToggleRow(
                                title: "任务执行成功时发送通知",
                                isOn: $settings.notifyOnSuccess
                            )
                            SettingsDivider()
                            SettingsToggleRow(
                                title: "定时任务错过时发送通知",
                                isOn: $settings.notifyOnMissedCron
                            )
                        }
                        .inkCard()
                    }

                    // Data Retention
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                        SectionHeader("数据保留", icon: .clock)

                        VStack(spacing: 0) {
                            SettingsRow(
                                title: "执行历史保留天数",
                                trailing: {
                                    HStack(spacing: 4) {
                                        TextField("", value: $settings.historyRetentionDays, format: .number)
                                            .textFieldStyle(.plain)
                                            .font(DesignToken.Typography.codeFont())
                                            .foregroundColor(DesignToken.Colors.ink)
                                            .frame(width: 50)
                                            .multilineTextAlignment(.trailing)
                                        Text("天")
                                            .font(DesignToken.Typography.uiFont(size: 14))
                                            .foregroundColor(DesignToken.Colors.inkSoft)
                                    }
                                }
                            )
                            SettingsDivider()
                            SettingsToggleRow(
                                title: "启动时自动清理过期记录",
                                isOn: $settings.autoCleanupOnLaunch
                            )
                        }
                        .inkCard()
                    }

                    // MCP Service
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                        SectionHeader("MCP 服务", icon: .server)

                        VStack(spacing: 0) {
                            SettingsRow(
                                title: "服务状态",
                                trailing: {
                                    HStack(spacing: 6) {
                                        StatusDot(color: DesignToken.Colors.green, filled: true, size: 9)
                                        Text("运行中")
                                            .font(DesignToken.Typography.uiFont(size: 14, weight: .medium))
                                            .foregroundColor(DesignToken.Colors.inkSoft)
                                    }
                                }
                            )
                            SettingsDivider()
                            SettingsRow(
                                title: "通信方式",
                                trailing: {
                                    Text("stdio（本地通信）")
                                        .font(DesignToken.Typography.uiFont(size: 14))
                                        .foregroundColor(DesignToken.Colors.inkSoft)
                                }
                            )
                            SettingsDivider()
                            SettingsRow(
                                title: "已连接客户端",
                                trailing: {
                                    Text("2")
                                        .font(DesignToken.Typography.uiFont(size: 14))
                                        .foregroundColor(DesignToken.Colors.inkSoft)
                                }
                            )
                        }
                        .inkCard()
                    }

                    // About
                    VStack(alignment: .leading, spacing: DesignToken.Spacing.space3) {
                        SectionHeader("关于", icon: .info)

                        VStack(spacing: 0) {
                            SettingsRow(
                                title: "版本",
                                trailing: {
                                    Text("1.0.0")
                                        .font(DesignToken.Typography.uiFont(size: 14))
                                        .foregroundColor(DesignToken.Colors.inkSoft)
                                }
                            )
                        }
                        .inkCard()
                    }
                }
                .padding(.horizontal, DesignToken.Spacing.space6)
                .padding(.vertical, DesignToken.Spacing.space6)
            }
        }
        .background(DesignToken.Colors.paper)
    }
}

/// 设置卡内分隔线 — 轻量 15% 墨线，两端留白。
struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(DesignToken.Colors.divider)
            .frame(height: 1)
            .padding(.horizontal, DesignToken.Spacing.space3)
    }
}

struct SettingsRow<Trailing: View>: View {
    let title: String
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack {
            Text(title)
                .font(DesignToken.Typography.uiFont(size: 14))
                .foregroundColor(DesignToken.Colors.ink)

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

    var body: some View {
        HStack {
            Text(title)
                .font(DesignToken.Typography.uiFont(size: 14))
                .foregroundColor(DesignToken.Colors.ink)

            Spacer()

            InkToggle(isOn: $isOn)
        }
        .padding(.horizontal, DesignToken.Spacing.space4)
        .padding(.vertical, DesignToken.Spacing.space3 + 2)
        .accessibilityElement(children: .combine)
    }
}
