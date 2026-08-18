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
    /// MCP Server 自检状态：真实探测本机二进制的 stdio server（替代 mock 数据）
    var mcpHealth: MCPHealthState = .idle
    var mcpExecutionCount = 0
    var mcpRecentExecutions: [ExecutionModel] = []

    enum MCPHealthState: Equatable {
        case idle
        case checking
        case ok(protocolVersion: String)
        case failed(String)
    }

    /// 供侧边栏状态点使用
    var mcpConnected: Bool {
        if case .ok = mcpHealth { return true }
        return false
    }

    /// 最近一次数据库错误（保存失败时记录，供 UI 展示）
    var errorMessage: String?

    var selectedSidebarItem: SidebarItem = .tasks

    private var database: DatabaseManager?
    private var executionObserver: NSObjectProtocol?

    enum SidebarItem: String, CaseIterable {
        case tasks = "任务"
        case executions = "历史"
        case settings = "设置"
        case mcpStatus = "MCP"
    }

    init(database: DatabaseManager? = nil) {
        let injected = database != nil
        if let database {
            self.database = database
        } else if let created = try? DatabaseManager() {
            self.database = created
        } else {
            self.database = nil
            errorMessage = "无法打开本地数据库，本次会话的数据不会保存"
        }
        // 清理"确实已死"的运行记录（其他存活进程如 MCP Server 拥有的记录不动）
        if let database {
            _ = try? database.interruptRunningExecutions(
                exceptOwnerPID: ProcessInfo.processInfo.processIdentifier)
        }
        reloadData()
        // 真实运行（非测试注入）时启动一次 MCP server 自检
        if !injected {
            runMCPHealthCheck()
        }
        // 执行记录落库时实时同步（覆盖自动重试产生的新记录）
        executionObserver = NotificationCenter.default.addObserver(
            forName: ExecutionRunner.executionRecordChanged, object: nil, queue: .main
        ) { [weak self] _ in
            self?.reloadExecutionsFromDatabase()
        }
    }

    deinit {
        if let executionObserver {
            NotificationCenter.default.removeObserver(executionObserver)
        }
    }

    /// 只刷新执行记录列表（执行/重试落库后的轻量同步）
    func reloadExecutionsFromDatabase() {
        guard let database else { return }
        executions = (try? database.fetchExecutions(limit: 200)) ?? executions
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

    /// 从数据库重新加载任务与执行记录（启动时/切回窗口时调用）
    func reloadData() {
        guard let database else { return }
        do {
            tasks = try database.fetchTasks()
            executions = try database.fetchExecutions(limit: 200)
        } catch {
            errorMessage = "加载数据失败：\(error.localizedDescription)"
        }
        reloadMCPStats()
    }

    // MARK: - MCP 状态（T14）

    /// MCP 相关统计：触发总次数与最近执行（来自数据库）
    func reloadMCPStats() {
        guard let database else { return }
        mcpExecutionCount = (try? database.countExecutions(triggerSource: "mcp")) ?? 0
        mcpRecentExecutions = (try? database.fetchExecutions(triggerSource: "mcp", limit: 5)) ?? []
    }

    /// 自检：spawn 本应用二进制的 mcp 模式，完成一次 initialize 握手
    func runMCPHealthCheck() {
        guard mcpHealth != .checking else { return }
        mcpHealth = .checking
        let binaryPath = Bundle.main.executableURL?.path ?? ""
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Self.probeMCPServer(binaryPath: binaryPath)
            DispatchQueue.main.async {
                self?.mcpHealth = result
            }
        }
    }

    private static func probeMCPServer(binaryPath: String) -> MCPHealthState {
        guard !binaryPath.isEmpty else { return .failed("无法定位应用二进制") }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: binaryPath)
        process.arguments = ["mcp"]
        let stdinPipe = Pipe()
        let stdoutPipe = Pipe()
        process.standardInput = stdinPipe
        process.standardOutput = stdoutPipe
        process.standardError = Pipe()

        do {
            try process.run()
        } catch {
            return .failed("无法启动 server 进程：\(error.localizedDescription)")
        }

        let request = #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"health-check","version":"1.0"}}}"#
            + "\n"
        stdinPipe.fileHandleForWriting.write(Data(request.utf8))

        final class ProbeBox {
            let lock = NSLock()
            var line: String?
        }
        let box = ProbeBox()
        stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
            let chunk = handle.availableData
            guard !chunk.isEmpty else { return }
            box.lock.lock()
            if box.line == nil, let index = chunk.firstIndex(of: UInt8(ascii: "\n")) {
                box.line = String(decoding: chunk[chunk.startIndex..<index], as: UTF8.self)
            }
            box.lock.unlock()
        }

        // 最多等 5 秒
        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline {
            box.lock.lock()
            let line = box.line
            box.lock.unlock()
            if line != nil { break }
            Thread.sleep(forTimeInterval: 0.05)
        }
        process.terminate()

        box.lock.lock()
        let line = box.line
        box.lock.unlock()
        stdoutPipe.fileHandleForReading.readabilityHandler = nil

        guard let line,
              let data = line.data(using: .utf8),
              let message = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let result = message["result"] as? [String: Any],
              let serverInfo = result["serverInfo"] as? [String: Any],
              serverInfo["name"] as? String == "TaskScheduler" else {
            return .failed("server 未返回有效的 initialize 应答")
        }
        return .ok(protocolVersion: result["protocolVersion"] as? String ?? "unknown")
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
        // 执行记录的数组同步统一走 executionRecordChanged 通知重载
        //（start 在主线程发通知时同步重载，后台完成时异步重载），这里不再手动插入
        ExecutionRunner.start(task, database: database, triggerSource: triggerSource) { [weak self] finished in
            self?.syncFinishedExecution(finished)
        }
    }

    /// 引擎完成后把最终记录同步进内存数组（GUI 实时刷新）
    private func syncFinishedExecution(_ finished: ExecutionModel) {
        guard let index = executions.firstIndex(where: { $0.id == finished.id }) else { return }
        executions[index] = finished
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
