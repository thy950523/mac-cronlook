import SwiftUI

// MARK: - Task List View

struct TaskListView: View {
    @Bindable var viewModel: TaskSchedulerViewModel
    @Bindable var themeManager: ThemeManager
    @State private var searchText = ""
    @State private var showNewTask = false
    @State private var taskToDelete: TaskModel?
    @State private var showDeleteAlert = false
    @State private var selectedTaskForEdit: TaskModel?
    @Environment(\.themeColors) var theme

    var filteredTasks: [TaskModel] {
        if searchText.isEmpty {
            return viewModel.tasks
        }
        return viewModel.tasks.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            ($0.description?.localizedCaseInsensitiveContains(searchText) ?? false)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("任务")
                    .font(DesignToken.Typography.uiFont(size: 28, weight: .bold))
                    .foregroundColor(theme.textPrimary)

                Spacer()

                ThemeToggleButton(isDarkMode: $themeManager.isDarkMode)

                PrimaryButton("新建任务", icon: "plus") {
                    showNewTask = true
                }
            }
            .liquidGlassNavigationBar(height: 60)
            .padding(.horizontal, DesignToken.Spacing.space6)
            .padding(.vertical, DesignToken.Spacing.space4)

            // Search and filters
            HStack(spacing: DesignToken.Spacing.space3) {
                SearchField(text: $searchText, placeholder: "搜索任务...")
                    .frame(maxWidth: 300)

                Spacer()
            }
            .padding(.horizontal, DesignToken.Spacing.space6)
            .padding(.bottom, DesignToken.Spacing.space4)

            Divider()
                .background(theme.borderSubtle.opacity(0.5))

            // Task list
            if filteredTasks.isEmpty {
                Spacer()
                EmptyStateView(
                    icon: "gearshape",
                    title: "还没有任务",
                    description: "创建第一个任务，开始自动化工作流程",
                    actionTitle: "新建任务"
                ) {
                    showNewTask = true
                }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: DesignToken.Spacing.space3) {
                        ForEach(filteredTasks) { task in
                            TaskCard(
                                task: task,
                                onRun: { viewModel.runTask(task) },
                                onToggle: { viewModel.toggleTaskEnabled(task) },
                                onEdit: { selectedTaskForEdit = task },
                                onDelete: {
                                    taskToDelete = task
                                    showDeleteAlert = true
                                },
                                onSelect: { viewModel.selectedTask = task }
                            )
                        }
                    }
                    .padding(DesignToken.Spacing.space6)
                }
            }
        }
        .background(theme.background)
        .sheet(isPresented: $showNewTask) {
            TaskFormView(viewModel: viewModel, mode: .create)
        }
        .sheet(item: $selectedTaskForEdit) { task in
            TaskFormView(viewModel: viewModel, mode: .edit(task))
        }
        .alert("确认删除", isPresented: $showDeleteAlert) {
            Button("取消", role: .cancel) { }
            Button("删除", role: .destructive) {
                if let task = taskToDelete {
                    viewModel.deleteTask(task)
                }
            }
        } message: {
            Text("确定要删除任务「\(taskToDelete?.name ?? "")」吗？此操作不可撤销。")
        }
        .onAppear {
            if viewModel.tasks.isEmpty {
                viewModel.loadSampleData()
            }
        }
    }
}
