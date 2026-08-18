import SwiftUI
import AppKit

/// 进程入口：`TaskScheduler mcp` 进入 MCP stdio Server 模式（agent 接入用），其余启动 GUI。
@main
enum TaskSchedulerEntry {
    static func main() {
        let arguments = CommandLine.arguments
        if arguments.contains("mcp") || arguments.contains("--mcp") {
            runMCPServer()
        } else {
            TaskSchedulerApp.main()
        }
    }

    private static func runMCPServer() {
        do {
            let database = try DatabaseManager()
            // 清理本进程前代残留的运行记录（GUI 等其他存活进程的记录不动）
            _ = try database.interruptRunningExecutions(
                exceptOwnerPID: ProcessInfo.processInfo.processIdentifier)
            FileHandle.standardError.write(
                Data("TaskScheduler MCP server running (stdio)\n".utf8))
            MCPServer(service: MCPService(database: database)).run()
            exit(0)
        } catch {
            FileHandle.standardError.write(
                Data("MCP server 启动失败：\(error)\n".utf8))
            exit(1)
        }
    }
}

struct TaskSchedulerApp: App {
    @State private var themeManager = ThemeManager()
    @State private var viewModel = TaskSchedulerViewModel()

    var body: some Scene {
        WindowGroup {
            MainContentView(viewModel: viewModel, themeManager: themeManager)
                .environment(\.themeColors, themeManager.isDarkMode ? .dark : .light)
                .preferredColorScheme(themeManager.colorScheme)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
    }
}

struct MainContentView: View {
    @Bindable var viewModel: TaskSchedulerViewModel
    @Bindable var themeManager: ThemeManager
    @Environment(\.themeColors) var theme

    var body: some View {
        HStack(spacing: 0) {
            // Sidebar
            SidebarView(viewModel: viewModel, themeManager: themeManager)
                .frame(width: 200)

            Divider()
                .background(theme.borderSubtle)

            // Detail content
            DetailContentView(viewModel: viewModel, themeManager: themeManager)
        }
        .frame(minWidth: 900, minHeight: 600)
        .background(theme.background)
        .onAppear {
            viewModel.startScheduler()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            // 其他进程（MCP Server）可能写入了新数据，切回窗口时自动刷新
            viewModel.reloadData()
        }
        .overlay(alignment: .top) {
            if let message = viewModel.errorMessage {
                ErrorToast(message: message)
                    .padding(.top, DesignToken.Spacing.space4)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                            withAnimation(DesignToken.Motion.hover) {
                                if viewModel.errorMessage == message {
                                    viewModel.errorMessage = nil
                                }
                            }
                        }
                    }
            }
        }
        .animation(DesignToken.Motion.hover, value: viewModel.errorMessage)
    }
}

/// 顶部轻提示：展示 ViewModel 的 errorMessage，自动消失
struct ErrorToast: View {
    let message: String
    @Environment(\.themeColors) var theme

    var body: some View {
        HStack(spacing: DesignToken.Spacing.space2) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14))
                .foregroundColor(DesignToken.Colors.statusWarning)
            Text(message)
                .font(DesignToken.Typography.uiFont(size: 13))
                .foregroundColor(theme.textPrimary)
                .lineLimit(2)
        }
        .padding(.horizontal, DesignToken.Spacing.space4)
        .padding(.vertical, DesignToken.Spacing.space3)
        .liquidGlassCard(cornerRadius: DesignToken.Radius.lg)
    }
}
