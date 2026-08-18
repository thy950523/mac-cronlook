import Foundation

/// 执行引擎统一入口：落 running 记录 → 调用脚本/HTTP 引擎 → 结果落库。
/// GUI（ViewModel）与 MCP Server 共用，保证两条入口的执行语义一致。
enum ExecutionRunner {
    /// 启动一次异步执行：立即保存并返回 running 记录；
    /// 引擎在后台线程完成后更新数据库，并把最终记录回调到主线程。
    @discardableResult
    static func start(
        _ task: TaskModel,
        database: DatabaseManager?,
        triggerSource: String,
        onCompletion: ((ExecutionModel) -> Void)? = nil
    ) -> ExecutionModel {
        var execution = ExecutionModel(
            taskId: task.id,
            taskName: task.name,
            status: .running,
            triggerSource: triggerSource,
            startedAt: Date()
        )
        try? database?.saveExecution(execution)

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

            if let onCompletion {
                DispatchQueue.main.async { onCompletion(execution) }
            }
        }
        return execution
    }

    /// 同步执行到完成（MCP quick_run 用），返回最终记录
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
