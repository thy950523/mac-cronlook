import SwiftUI
import AppKit

// MARK: - Sidebar（方案 A · 强手绘风）
//
// 整幅品牌浅蓝打底，右缘一条 2px 墨色实线与主视窗分割；
// 选中项是一块"贴上去的纸片"（纸面 + 墨框 + 2px 硬阴影）。

struct SidebarView: View {
    @Bindable var viewModel: TaskSchedulerViewModel

    var body: some View {
        VStack(spacing: 0) {
            // Logo area（顶部让出交通灯按钮的高度）
            HStack(spacing: DesignToken.Spacing.space3) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 38, height: 38)
                    .clipShape(RoundedRectangle(cornerRadius: DesignToken.Radius.sm))

                Text("CronRelay")
                    .font(DesignToken.Typography.uiFont(size: 16, weight: .bold))
                    .foregroundColor(DesignToken.Colors.ink)
            }
            .padding(.horizontal, DesignToken.Spacing.space4)
            .padding(.top, 40)
            .padding(.bottom, DesignToken.Spacing.space5)
            .frame(maxWidth: .infinity, alignment: .leading)

            // Navigation items
            VStack(alignment: .leading, spacing: DesignToken.Spacing.space2) {
                ForEach(TaskSchedulerViewModel.SidebarItem.allCases, id: \.self) { item in
                    SidebarItemView(
                        item: item,
                        isSelected: viewModel.selectedSidebarItem == item,
                        badge: item == .tasks ? viewModel.tasks.count : nil
                    ) {
                        withAnimation(DesignToken.Motion.selection) {
                            viewModel.selectedSidebarItem = item
                            // 从详情页切走时同步关闭详情，否则详情会一直盖住目标页面
                            viewModel.selectedTask = nil
                        }
                    }
                }
            }
            .padding(.horizontal, DesignToken.Spacing.space3)

            Spacer()

            // MCP Status indicator
            HStack(spacing: DesignToken.Spacing.space2) {
                PulsingStatusDot(
                    color: viewModel.mcpConnected
                        ? DesignToken.Colors.green
                        : DesignToken.Colors.rust
                )

                Text("MCP")
                    .font(DesignToken.Typography.uiFont(size: 12, weight: .medium))
                    .foregroundColor(DesignToken.Colors.ink)

                Spacer()

                Text(viewModel.mcpConnected ? "在线" : "离线")
                    .font(DesignToken.Typography.uiFont(size: 11, weight: .bold))
                    .foregroundColor(DesignToken.Colors.ink)
            }
            .padding(.horizontal, DesignToken.Spacing.space3)
            .padding(.vertical, DesignToken.Spacing.space2)
            .background(
                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                    .fill(DesignToken.Colors.paper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DesignToken.Radius.sm)
                    .stroke(DesignToken.Colors.line, lineWidth: DesignToken.Line.borderThin)
            )
            .padding(DesignToken.Spacing.space3)
        }
        .background(DesignToken.Colors.blue)
        .overlay(alignment: .trailing) {
            // 与主视窗的 2px 墨色分割线
            Rectangle()
                .fill(DesignToken.Colors.line)
                .frame(width: DesignToken.Line.border)
        }
    }
}

struct SidebarItemView: View {
    let item: TaskSchedulerViewModel.SidebarItem
    let isSelected: Bool
    let badge: Int?
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: DesignToken.Spacing.space3) {
                SketchIcon(item.sketchIcon, size: 20)
                    .frame(width: 24)

                Text(item.rawValue)
                    .font(DesignToken.Typography.uiFont(size: 13, weight: isSelected ? .bold : .medium))
                    .foregroundColor(DesignToken.Colors.ink)

                if let badge = badge {
                    Spacer()
                    Text("\(badge)")
                        .font(DesignToken.Typography.uiFont(size: 11, weight: .bold))
                        .foregroundColor(DesignToken.Colors.ink)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 5)
                                .fill(DesignToken.Colors.paperBright)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5)
                                .stroke(DesignToken.Colors.line, lineWidth: 1.2)
                        )
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, DesignToken.Spacing.space3)
            .padding(.vertical, DesignToken.Spacing.space2)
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
                    .stroke(
                        isSelected ? DesignToken.Colors.ink : Color.clear,
                        lineWidth: DesignToken.Line.border
                    )
            )
        }
        .buttonStyle(InkFlatButtonStyle())
        .onHover { hovering in
            withAnimation(DesignToken.Motion.hover) {
                isHovered = hovering
            }
        }
        .accessibilityLabel(item.rawValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// 选中 = 贴纸片；悬停 = 更浅的蓝；静止 = 融入侧边栏底色
    private var fillColor: Color {
        if isSelected { return DesignToken.Colors.paperBright }
        if isHovered { return DesignToken.Colors.blueHover }
        return Color.clear
    }
}
