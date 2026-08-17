import Foundation
import SwiftUI

// MARK: - ViewModels

@Observable
class TaskSchedulerViewModel {
    var tasks: [TaskModel] = []
    var executions: [ExecutionModel] = []
    var settings: AppSettings = AppSettings()
    var selectedTask: TaskModel?
    var isLoading = false
    var mcpConnected = true
    var mcpConnectedClients = 2
    /// 最近一次数据库错误（保存失败时记录，供 UI 展示）
    var errorMessage: String?

    var selectedSidebarItem: SidebarItem = .tasks

    private let database: DatabaseManager?

    enum SidebarItem: String, CaseIterable {
        case tasks = "任务"
        case executions = "历史"
        case settings = "设置"
        case mcpStatus = "MCP"
    }

    init(database: DatabaseManager? = nil) {
        if let database {
            self.database = database
        } else if let created = try? DatabaseManager() {
            self.database = created
        } else {
            self.database = nil
            errorMessage = "无法打开本地数据库，本次会话的数据不会保存"
        }
        reloadData()
    }

    // MARK: - Computed

    var enabledTasks: [TaskModel] {
        tasks.filter { $0.enabled }
    }

    var disabledTasks: [TaskModel] {
        tasks.filter { !$0.enabled }
    }

    var runningExecutions: [ExecutionModel] {
        executions.filter { $0.status == .running }
    }

    var successRate: Double {
        let completed = executions.filter { $0.status == .success || $0.status == .failed }
        guard !completed.isEmpty else { return 0 }
        let successes = Double(completed.filter { $0.status == .success }.count)
        return successes / Double(completed.count) * 100
    }

    // MARK: - Data Loading

    /// 从数据库重新加载任务与执行记录（启动时调用）
    func reloadData() {
        guard let database else { return }
        do {
            tasks = try database.fetchTasks()
            executions = try database.fetchExecutions(limit: 200)
        } catch {
            errorMessage = "加载数据失败：\(error.localizedDescription)"
        }
    }

    // MARK: - Actions

    func createTask(_ task: TaskModel) {
        var newTask = task
        newTask.createdAt = Date()
        newTask.updatedAt = Date()
        do {
            try database?.saveTask(newTask)
            // 列表按创建时间倒序，新任务插到最前，与 reloadData 的排序保持一致
            tasks.insert(newTask, at: 0)
        } catch {
            errorMessage = "保存任务失败：\(error.localizedDescription)"
        }
    }

    func updateTask(_ task: TaskModel) {
        var updated = task
        updated.updatedAt = Date()
        do {
            try database?.saveTask(updated)
            if let index = tasks.firstIndex(where: { $0.id == updated.id }) {
                tasks[index] = updated
            } else {
                tasks.insert(updated, at: 0)
            }
            if selectedTask?.id == updated.id {
                selectedTask = updated
            }
        } catch {
            errorMessage = "保存任务失败：\(error.localizedDescription)"
        }
    }

    func deleteTask(_ task: TaskModel) {
        do {
            // 执行记录由数据库外键级联删除
            try database?.deleteTask(id: task.id)
            tasks.removeAll { $0.id == task.id }
            executions.removeAll { $0.taskId == task.id }
            if selectedTask?.id == task.id {
                selectedTask = nil
            }
        } catch {
            errorMessage = "删除任务失败：\(error.localizedDescription)"
        }
    }

    func toggleTaskEnabled(_ task: TaskModel) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        var updated = tasks[index]
        updated.enabled.toggle()
        updated.updatedAt = Date()
        do {
            try database?.saveTask(updated)
            tasks[index] = updated
            if selectedTask?.id == updated.id {
                selectedTask = updated
            }
        } catch {
            errorMessage = "更新任务失败：\(error.localizedDescription)"
        }
    }

    /// 手动触发执行。Shell/Python 走真实执行引擎；HTTP 引擎（T5）就绪前直接标记失败。
    func runTask(_ task: TaskModel) {
        if task.type == .http {
            runHTTPTaskNotImplemented(task)
            return
        }
        var execution = ExecutionModel(
            taskId: task.id,
            taskName: task.name,
            status: .running,
            triggerSource: "manual",
            startedAt: Date()
        )
        do {
            try database?.saveExecution(execution)
        } catch {
            errorMessage = "记录执行失败：\(error.localizedDescription)"
        }
        executions.insert(execution, at: 0)

        let startedAt = Date()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = ScriptExecutor.run(
                command: task.command ?? "",
                interpreter: ScriptExecutor.resolveInterpreter(for: task),
                timeoutSeconds: task.timeoutSeconds
            )
            let finishedAt = Date()
            DispatchQueue.main.async {
                self?.completeExecution(
                    id: execution.id,
                    status: result.timedOut ? .timeout : (result.exitCode == 0 ? .success : .failed),
                    finishedAt: finishedAt,
                    duration: finishedAt.timeIntervalSince(startedAt),
                    exitCode: Int(result.exitCode),
                    output: result.output,
                    errorOutput: result.errorOutput
                )
            }
        }
    }

    private func runHTTPTaskNotImplemented(_ task: TaskModel) {
        var execution = ExecutionModel(
            taskId: task.id,
            taskName: task.name,
            status: .failed,
            triggerSource: "manual",
            startedAt: Date(),
            finishedAt: Date()
        )
        execution.errorOutput = "HTTP 执行引擎尚未实现（T5），当前仅支持 Shell/Python 脚本任务"
        do {
            try database?.saveExecution(execution)
            executions.insert(execution, at: 0)
        } catch {
            errorMessage = "记录执行失败：\(error.localizedDescription)"
        }
    }

    private func completeExecution(
        id: UUID,
        status: ExecutionStatus,
        finishedAt: Date,
        duration: TimeInterval,
        exitCode: Int?,
        output: String?,
        errorOutput: String?
    ) {
        guard let index = executions.firstIndex(where: { $0.id == id }) else { return }
        var execution = executions[index]
        execution.status = status
        execution.finishedAt = finishedAt
        execution.durationSeconds = duration
        execution.exitCode = exitCode
        execution.output = output
        execution.errorOutput = (errorOutput?.isEmpty == false) ? errorOutput : nil
        executions[index] = execution
        _ = try? database?.saveExecution(execution)
    }

    func executionsForTask(_ task: TaskModel) -> [ExecutionModel] {
        executions.filter { $0.taskId == task.id }
    }

    func groupedExecutions() -> [(String, [ExecutionModel])] {
        let formatter = DateFormatter()
        formatter.dateFormat = "M月d日"
        let grouped = Dictionary(grouping: executions) { formatter.string(from: $0.startedAt ?? Date()) }
        return grouped.sorted { lhs, rhs in
            let formatter = DateFormatter()
            formatter.dateFormat = "M月d日"
            guard let d1 = formatter.date(from: lhs.key),
                  let d2 = formatter.date(from: rhs.key) else { return false }
            return d1 > d2
        }
    }
}
