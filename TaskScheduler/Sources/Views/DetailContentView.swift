import SwiftUI

struct DetailContentView: View {
    @Bindable var viewModel: TaskSchedulerViewModel
    @Bindable var themeManager: ThemeManager

    var body: some View {
        Group {
            if let task = viewModel.selectedTask {
                TaskDetailView(task: task, viewModel: viewModel, themeManager: themeManager)
            } else {
                switch viewModel.selectedSidebarItem {
                case .tasks:
                    TaskListView(viewModel: viewModel, themeManager: themeManager)
                case .executions:
                    ExecutionListView(viewModel: viewModel, themeManager: themeManager)
                case .settings:
                    SettingsView(themeManager: themeManager)
                case .mcpStatus:
                    MCPStatusView(viewModel: viewModel, themeManager: themeManager)
                }
            }
        }
    }
}
