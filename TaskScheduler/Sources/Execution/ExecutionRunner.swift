import Foundation

/// 执行引擎统一入口：落 running 记录 → 调用脚本/HTTP 引擎 → 结果落库（失败自动重试）。
/// GUI（ViewModel）与 MCP Server 共用，保证两条入口的执行语义一致。
enum ExecutionRunner {
    /// 每次执行记录落库后广播（同进程内 GUI 同步用；跨进程各管各的）
    static let executionRecordChanged = Notification.Name("TaskScheduler.executionRecordChanged")

    /// 启动一次异步执行：立即保存并返回 running 记录；
    /// 引擎在后台线程完成后更新数据库，并把最终记录回调到主线程。
    /// 失败/超时且任务配置了重试时，按间隔自动以 attempt+1 再跑。
    @discardableResult
    static func start(
        _ task: TaskModel,
        database: DatabaseManager?,
        triggerSource: String,
        attempt: Int = 1,
        onCompletion: ((ExecutionModel) -> Void)? = nil
    ) -> ExecutionModel {
        var execution = ExecutionModel(
            taskId: task.id,
            taskName: task.name,
            status: .running,
            triggerSource: triggerSource,
            startedAt: Date()
        )
        execution.attempt = attempt
        try? database?.saveExecution(execution)
        NotificationCenter.default.post(name: executionRecordChanged, object: nil)

        let startedAt = execution.startedAt ?? Date()
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = perform(task: task)
            execution.status = outcome.status
            execution.finishedAt = Date()
            execution.durationSeconds = execution.finishedAt!.timeIntervalSince(startedAt)
            execution.exitCode = outcome.exitCode
            execution.output = outcome.output
            execution.errorOutput = outcome.errorOutput
            execution.httpStatusCode = outcome.httpStatusCode
            execution.httpResponseBody = outcome.httpResponseBody
            try? database?.saveExecution(execution)
            NotificationCenter.default.post(name: executionRecordChanged, object: nil)

            if let onCompletion {
                DispatchQueue.main.async { onCompletion(execution) }
            }

            scheduleRetryIfAppropriate(task: task, finished: execution, database: database)
        }
        return execution
    }

    /// 同步执行到完成（MCP quick_run 用），返回最终记录。
    /// 同步语义不做自动重试——调用方在等结果，重试会阻塞到超时。
    static func runSync(
        _ task: TaskModel,
        database: DatabaseManager?,
        triggerSource: String
    ) -> ExecutionModel {
        var execution = ExecutionModel(
            taskId: task.id,
            taskName: task.name,
            status: .running,
            triggerSource: triggerSource,
            startedAt: Date()
        )
        try? database?.saveExecution(execution)

        let outcome = perform(task: task)
        execution.status = outcome.status
        execution.finishedAt = Date()
        execution.durationSeconds = execution.finishedAt!.timeIntervalSince(execution.startedAt ?? Date())
        execution.exitCode = outcome.exitCode
        execution.output = outcome.output
        execution.errorOutput = outcome.errorOutput
        execution.httpStatusCode = outcome.httpStatusCode
        execution.httpResponseBody = outcome.httpResponseBody
        try? database?.saveExecution(execution)
        return execution
    }

    // MARK: - 重试

    private static func scheduleRetryIfAppropriate(
        task: TaskModel,
        finished: ExecutionModel,
        database: DatabaseManager?
    ) {
        guard finished.status == .failed || finished.status == .timeout else { return }
        guard task.retryCount > 0, finished.attempt <= task.retryCount else { return }

        let delay = Double(max(1, task.retryInterval))
        DispatchQueue.global().asyncAfter(deadline: .now() + delay) {
            guard let database else { return }
            // 重试前重新取最新定义：任务可能已被删除/禁用/修改
            guard let fresh = (try? database.fetchTask(id: task.id)) ?? nil,
                  fresh.enabled else { return }
            // 已有运行实例时放弃本次重试（同任务单实例规则）
            if ((try? database.fetchRunningExecution(taskId: task.id)) ?? nil) != nil { return }

            start(
                fresh,
                database: database,
                triggerSource: finished.triggerSource,
                attempt: finished.attempt + 1
            )
        }
    }

    // MARK: - Internals

    private struct Outcome {
        let status: ExecutionStatus
        let exitCode: Int?
        let output: String?
        let errorOutput: String?
        let httpStatusCode: Int?
        let httpResponseBody: String?
    }

    private static func perform(task: TaskModel) -> Outcome {
        switch task.type {
        case .http:
            let result = HTTPExecutor.run(
                url: task.url ?? "",
                method: task.method ?? "GET",
                headers: task.headers,
                body: task.body,
                timeoutSeconds: task.timeoutSeconds
            )
            return Outcome(
                status: result.timedOut ? .timeout : (result.succeeded ? .success : .failed),
                exitCode: nil,
                output: nil,
                errorOutput: result.errorOutput.isEmpty ? nil : result.errorOutput,
                httpStatusCode: result.httpStatusCode,
                httpResponseBody: result.responseBody.isEmpty ? nil : result.responseBody
            )
        case .shell, .python:
            let result = ScriptExecutor.run(
                command: task.command ?? "",
                interpreter: ScriptExecutor.resolveInterpreter(for: task),
                timeoutSeconds: task.timeoutSeconds
            )
            return Outcome(
                status: result.timedOut ? .timeout : (result.exitCode == 0 ? .success : .failed),
                exitCode: Int(result.exitCode),
                output: result.output,
                errorOutput: result.errorOutput.isEmpty ? nil : result.errorOutput,
                httpStatusCode: nil,
                httpResponseBody: nil
            )
        }
    }
}
