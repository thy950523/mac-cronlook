import Foundation

/// MCP 工具的业务实现：直接操作 DatabaseManager 与 ExecutionRunner，不依赖 GUI 层
final class MCPService {
    private let database: DatabaseManager

    init(database: DatabaseManager) {
        self.database = database
    }

    struct MCPError: Error {
        let message: String
        init(_ message: String) { self.message = message }
    }

    /// 调用工具，返回给客户端的文本（JSON）
    func callTool(name: String, arguments: [String: Any]) throws -> String {
        switch name {
        case "task_create": return try taskCreate(arguments)
        case "task_list": return try taskList(arguments)
        case "task_get": return try taskGet(arguments)
        case "task_update": return try taskUpdate(arguments)
        case "task_delete": return try taskDelete(arguments)
        case "task_run": return try taskRun(arguments)
        case "execution_get": return try executionGet(arguments)
        case "execution_list": return try executionList(arguments)
        case "quick_run": return try quickRun(arguments)
        default: throw MCPError("未知工具：\(name)")
        }
    }

    // MARK: - 任务管理

    private func taskCreate(_ args: [String: Any]) throws -> String {
        guard let name = args["name"] as? String, !name.isEmpty else {
            throw MCPError("参数 name（任务名）不能为空")
        }
        let type = Self.parseTaskType(args["type"])
        guard let trigger = Self.parseTrigger(args["trigger"]) else {
            throw MCPError("参数 trigger 必须为 manual 或 cron")
        }

        var task = TaskModel(name: name, type: type, trigger: trigger)
        task.description = args["description"] as? String
        task.command = args["command"] as? String
        task.scriptInterpreter = args["interpreter"] as? String
        if type == .http {
            task.url = args["url"] as? String
            task.method = (args["method"] as? String)?.uppercased() ?? "GET"
            if let headers = args["headers"] as? [String: String] {
                task.headers = headers
            }
            task.body = args["body"] as? String
        }
        if let timeout = args["timeoutSeconds"] as? Int, timeout > 0 {
            task.timeoutSeconds = timeout
        }
        if let retryCount = args["retryCount"] as? Int, (0...3).contains(retryCount) {
            task.retryCount = retryCount
        }
        if trigger == .cron {
            guard let cron = args["cronExpression"] as? String, !cron.isEmpty else {
                throw MCPError("定时任务（trigger=cron）必须提供 cronExpression（5 段式）")
            }
            guard case .success = CronExpression.parse(cron) else {
                throw MCPError("cronExpression 无效：\(cron)")
            }
            task.cronExpression = cron
        }
        try database.saveTask(task)
        return Self.json([
            "taskId": task.id.uuidString,
            "status": "created",
            "hint": "用 task_run 触发执行，execution_get 查询结果",
        ])
    }

    private func taskList(_ args: [String: Any]) throws -> String {
        let tasks = try database.fetchTasks()
        let includeDisabled = (args["includeDisabled"] as? Bool) ?? true
        let filtered = includeDisabled ? tasks : tasks.filter { $0.enabled }
        return Self.json(["tasks": filtered.map(Self.taskDict), "count": filtered.count])
    }

    private func taskGet(_ args: [String: Any]) throws -> String {
        let task = try fetchTaskArgument(args)
        let executions = try database.fetchExecutions(taskId: task.id, limit: 10)
        return Self.json([
            "task": Self.taskDict(task),
            "executions": executions.map(Self.executionDict),
        ])
    }

    private func taskUpdate(_ args: [String: Any]) throws -> String {
        var task = try fetchTaskArgument(args)

        if let name = args["name"] as? String, !name.isEmpty { task.name = name }
        if let description = args["description"] as? String { task.description = description }
        if let command = args["command"] as? String { task.command = command }
        if let url = args["url"] as? String { task.url = url }
        if let method = args["method"] as? String { task.method = method.uppercased() }
        if let body = args["body"] as? String { task.body = body }
        if let headers = args["headers"] as? [String: String] { task.headers = headers }
        if let enabled = args["enabled"] as? Bool { task.enabled = enabled }
        if let timeout = args["timeoutSeconds"] as? Int, timeout > 0 { task.timeoutSeconds = timeout }
        if let retryCount = args["retryCount"] as? Int, (0...3).contains(retryCount) {
            task.retryCount = retryCount
        }
        if let cron = args["cronExpression"] as? String {
            guard case .success = CronExpression.parse(cron) else {
                throw MCPError("cronExpression 无效：\(cron)")
            }
            task.cronExpression = cron
        }
        try database.saveTask(task)
        return Self.json(["taskId": task.id.uuidString, "status": "updated"])
    }

    private func taskDelete(_ args: [String: Any]) throws -> String {
        let task = try fetchTaskArgument(args)
        guard try database.deleteTask(id: task.id) else {
            throw MCPError("任务不存在：\(task.id.uuidString)")
        }
        return Self.json(["taskId": task.id.uuidString, "status": "deleted"])
    }

    // MARK: - 任务执行

    private func taskRun(_ args: [String: Any]) throws -> String {
        let task = try fetchTaskArgument(args)
        let execution = ExecutionRunner.start(task, database: database, triggerSource: "mcp")
        return Self.json([
            "executionId": execution.id.uuidString,
            "taskId": task.id.uuidString,
            "status": "running",
            "hint": "执行已后台启动，用 execution_get 查询结果",
        ])
    }

    private func quickRun(_ args: [String: Any]) throws -> String {
        guard let name = args["name"] as? String, !name.isEmpty else {
            throw MCPError("参数 name（任务名）不能为空")
        }
        guard let command = args["command"] as? String, !command.isEmpty else {
            throw MCPError("参数 command 不能为空")
        }
        var task = TaskModel(name: name, type: .shell, command: command, trigger: .manual)
        task.scriptInterpreter = args["interpreter"] as? String
        if let timeout = args["timeoutSeconds"] as? Int, timeout > 0 {
            task.timeoutSeconds = timeout
        }
        try database.saveTask(task)

        let execution = ExecutionRunner.runSync(task, database: database, triggerSource: "mcp")
        var result: [String: Any] = [
            "taskId": task.id.uuidString,
            "executionId": execution.id.uuidString,
            "status": execution.status.rawValue,
            "durationSeconds": execution.durationSeconds,
        ]
        if let exitCode = execution.exitCode { result["exitCode"] = exitCode }
        if let output = execution.output { result["output"] = output }
        if let errorOutput = execution.errorOutput { result["errorOutput"] = errorOutput }
        return Self.json(result)
    }

    // MARK: - 执行记录

    private func executionGet(_ args: [String: Any]) throws -> String {
        guard let idString = args["executionId"] as? String,
              let id = UUID(uuidString: idString) else {
            throw MCPError("参数 executionId 无效")
        }
        guard let execution = try database.fetchExecution(id: id) else {
            throw MCPError("执行记录不存在：\(idString)")
        }
        return Self.json(["execution": Self.executionDict(execution)])
    }

    private func executionList(_ args: [String: Any]) throws -> String {
        let limit = min((args["limit"] as? Int) ?? 10, 100)
        let executions: [ExecutionModel]
        if let idString = args["taskId"] as? String, let taskId = UUID(uuidString: idString) {
            executions = try database.fetchExecutions(taskId: taskId, limit: limit)
        } else {
            executions = try database.fetchExecutions(limit: limit)
        }
        return Self.json(["executions": executions.map(Self.executionDict), "count": executions.count])
    }

    // MARK: - Internals

    private func fetchTaskArgument(_ args: [String: Any]) throws -> TaskModel {
        guard let idString = args["taskId"] as? String, let id = UUID(uuidString: idString) else {
            throw MCPError("参数 taskId 无效")
        }
        guard let task = try database.fetchTask(id: id) else {
            throw MCPError("任务不存在：\(idString)")
        }
        return task
    }

    private static func parseTaskType(_ value: Any?) -> TaskType {
        switch (value as? String)?.lowercased() {
        case "python", "python3": return .python
        case "http": return .http
        default: return .shell
        }
    }

    private static func parseTrigger(_ value: Any?) -> TriggerType? {
        switch (value as? String)?.lowercased() {
        case "cron": return .cron
        case "manual", nil: return .manual
        default: return nil
        }
    }

    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static func taskDict(_ task: TaskModel) -> [String: Any] {
        var dict: [String: Any] = [
            "id": task.id.uuidString,
            "name": task.name,
            "type": task.type.rawValue,
            "trigger": task.trigger.rawValue,
            "enabled": task.enabled,
            "timeoutSeconds": task.timeoutSeconds,
        ]
        if let description = task.description { dict["description"] = description }
        if let command = task.command { dict["command"] = command }
        if let cron = task.cronExpression { dict["cronExpression"] = cron }
        if let url = task.url { dict["url"] = url }
        if let method = task.method { dict["method"] = method }
        return dict
    }

    static func executionDict(_ execution: ExecutionModel) -> [String: Any] {
        var dict: [String: Any] = [
            "id": execution.id.uuidString,
            "taskId": execution.taskId.uuidString,
            "taskName": execution.taskName,
            "status": execution.status.rawValue,
            "triggerSource": execution.triggerSource,
            "durationSeconds": execution.durationSeconds,
        ]
        if let started = execution.startedAt { dict["startedAt"] = isoFormatter.string(from: started) }
        if let finished = execution.finishedAt { dict["finishedAt"] = isoFormatter.string(from: finished) }
        if let exitCode = execution.exitCode { dict["exitCode"] = exitCode }
        if let output = execution.output { dict["output"] = output }
        if let errorOutput = execution.errorOutput { dict["errorOutput"] = errorOutput }
        if let code = execution.httpStatusCode { dict["httpStatusCode"] = code }
        if let body = execution.httpResponseBody { dict["httpResponseBody"] = body }
        return dict
    }

    static func json(_ object: [String: Any]) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}
