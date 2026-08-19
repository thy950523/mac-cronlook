import SwiftUI

struct DetailContentView: View {
    @Bindable var viewModel: TaskSchedulerViewModel

    var body: some View {
        Group {
            if let task = viewModel.selectedTask {
                TaskDetailView(task: task, viewModel: viewModel)
            } else {
                switch viewModel.selectedSidebarItem {
                case .tasks:
                    TaskListView(viewModel: viewModel)
                case .executions:
                    ExecutionListView(viewModel: viewModel)
                case .settings:
                    SettingsView()
                case .mcpStatus:
                    MCPStatusView(viewModel: viewModel)
                }
            }
        }
    }
}
