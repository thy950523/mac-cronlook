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
        // 上次会话退出时仍在运行的记录已无进程依附，标记为中断失败
        if let database {
            _ = try? database.interruptRunningExecutions()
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

    // MARK: - 定时调度（T9）

    private let scheduler = CronScheduler()

    /// 启动每分钟的 cron 检查（App 启动时调用一次，重复调用安全）
    func startScheduler() {
        scheduler.start { [weak self] minute in
            self?.triggerDueCronTasks(at: minute)
        }
    }

    /// 触发所有命中该分钟的启用 cron 任务（调度器每分钟调用；测试直接调用）
    func triggerDueCronTasks(at minute: Date) {
        for task in tasks {
            guard task.enabled, task.trigger == .cron,
                  let expression = task.cronExpression else { continue }
            guard case .success(let cron) = CronExpression.parse(expression),
                  cron.matches(minute) else { continue }
            // cron 触发的并发跳过是正常现象，静默处理（手动触发才提示）
            executeTask(task, triggerSource: "cron", notifyRejection: false)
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

    /// 手动触发执行：Shell/Python 走脚本引擎，HTTP 走请求引擎，全程落库。
    /// 视图层可能持有编辑前的过期副本，这里始终按 id 从任务表取最新定义执行。
    /// 并发规则：不同任务并行；同一任务默认同时只允许一个实例，
    /// settings.allowConcurrentExecution 为 true 时放行。
    func runTask(_ task: TaskModel) {
        executeTask(task, triggerSource: "manual", notifyRejection: true)
    }

    private func executeTask(_ task: TaskModel, triggerSource: String, notifyRejection: Bool) {
        guard let task = tasks.first(where: { $0.id == task.id }) else {
            if notifyRejection {
                errorMessage = "任务不存在或已删除，无法执行"
            }
            return
        }
        // 禁用的任务只允许手动触发，调度器不会碰它
        guard triggerSource == "manual" || task.enabled else { return }
        if !settings.allowConcurrentExecution,
           let running = (try? database?.fetchRunningExecution(taskId: task.id)) ?? nil {
            if notifyRejection {
                errorMessage = "任务「\(task.name)」正在执行中（\(running.startedAt.map { Self.timeFormatter.string(from: $0) } ?? "刚刚")开始），已忽略本次触发"
            }
            return
        }
        let execution = startExecution(for: task, triggerSource: triggerSource)
        let startedAt = Date()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result: (status: ExecutionStatus, exitCode: Int?, output: String?,
                         errorOutput: String?, httpStatusCode: Int?, httpResponseBody: String?)
            switch task.type {
            case .http:
                let http = HTTPExecutor.run(
                    url: task.url ?? "",
                    method: task.method ?? "GET",
                    headers: task.headers,
                    body: task.body,
                    timeoutSeconds: task.timeoutSeconds
                )
                result = (
                    http.timedOut ? .timeout : (http.succeeded ? .success : .failed),
                    nil, nil,
                    http.errorOutput.isEmpty ? nil : http.errorOutput,
                    http.httpStatusCode,
                    http.responseBody.isEmpty ? nil : http.responseBody
                )
            case .shell, .python:
                let script = ScriptExecutor.run(
                    command: task.command ?? "",
                    interpreter: ScriptExecutor.resolveInterpreter(for: task),
                    timeoutSeconds: task.timeoutSeconds
                )
                result = (
                    script.timedOut ? .timeout : (script.exitCode == 0 ? .success : .failed),
                    Int(script.exitCode),
                    script.output,
                    script.errorOutput.isEmpty ? nil : script.errorOutput,
                    nil, nil
                )
            }

            let finishedAt = Date()
            DispatchQueue.main.async {
                self?.completeExecution(
                    id: execution.id,
                    status: result.status,
                    finishedAt: finishedAt,
                    duration: finishedAt.timeIntervalSince(startedAt),
                    exitCode: result.exitCode,
                    output: result.output,
                    errorOutput: result.errorOutput,
                    httpStatusCode: result.httpStatusCode,
                    httpResponseBody: result.httpResponseBody
                )
            }
        }
    }

    private func startExecution(for task: TaskModel, triggerSource: String) -> ExecutionModel {
        let execution = ExecutionModel(
            taskId: task.id,
            taskName: task.name,
            status: .running,
            triggerSource: triggerSource,
            startedAt: Date()
        )
        do {
            try database?.saveExecution(execution)
        } catch {
            errorMessage = "记录执行失败：\(error.localizedDescription)"
        }
        executions.insert(execution, at: 0)
        return execution
    }

    private func completeExecution(
        id: UUID,
        status: ExecutionStatus,
        finishedAt: Date,
        duration: TimeInterval,
        exitCode: Int? = nil,
        output: String? = nil,
        errorOutput: String? = nil,
        httpStatusCode: Int? = nil,
        httpResponseBody: String? = nil
    ) {
        guard let index = executions.firstIndex(where: { $0.id == id }) else { return }
        var execution = executions[index]
        execution.status = status
        execution.finishedAt = finishedAt
        execution.durationSeconds = duration
        execution.exitCode = exitCode
        execution.output = output
        execution.errorOutput = errorOutput
        execution.httpStatusCode = httpStatusCode
        execution.httpResponseBody = httpResponseBody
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

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()
}
