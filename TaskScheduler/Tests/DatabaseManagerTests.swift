import XCTest
@testable import TaskScheduler

final class DatabaseManagerTests: XCTestCase {
    private var db: DatabaseManager!

    override func setUpWithError() throws {
        db = try DatabaseManager(inMemory: true)
    }

    private func makeTask(
        name: String = "测试任务",
        type: TaskType = .shell,
        trigger: TriggerType = .cron
    ) -> TaskModel {
        TaskModel(
            name: name,
            description: "用于测试",
            type: type,
            command: "echo hello",
            scriptInterpreter: "bash",
            headers: ["Content-Type": "application/json"],
            trigger: trigger,
            cronExpression: trigger == .cron ? "*/15 * * * *" : nil
        )
    }

    private func makeExecution(
        taskId: UUID,
        status: ExecutionStatus = .success,
        startedAt: Date = Date()
    ) -> ExecutionModel {
        ExecutionModel(
            taskId: taskId,
            taskName: "测试任务",
            status: status,
            triggerSource: "manual",
            startedAt: startedAt
        )
    }

    // MARK: - Tasks

    func testTaskRoundTrip() throws {
        let task = makeTask()
        try db.saveTask(task)

        let fetched = try XCTUnwrap(try db.fetchTask(id: task.id))
        XCTAssertEqual(fetched.name, task.name)
        XCTAssertEqual(fetched.description, "用于测试")
        XCTAssertEqual(fetched.type, .shell)
        XCTAssertEqual(fetched.scriptInterpreter, "bash")
        XCTAssertEqual(fetched.command, "echo hello")
        XCTAssertEqual(fetched.trigger, .cron)
        XCTAssertEqual(fetched.cronExpression, "*/15 * * * *")
        XCTAssertEqual(fetched.headers?["Content-Type"], "application/json")
        XCTAssertTrue(fetched.enabled)
        XCTAssertEqual(fetched.timeoutSeconds, 300)
        XCTAssertEqual(fetched.retryCount, 0)
        XCTAssertEqual(fetched.retryInterval, 60)
    }

    func testHTTPTaskRoundTrip() throws {
        var task = makeTask(type: .http, trigger: .manual)
        task.url = "https://api.example.com/data"
        task.method = "POST"
        task.body = "{\"page\": 1}"
        try db.saveTask(task)

        let fetched = try XCTUnwrap(try db.fetchTask(id: task.id))
        XCTAssertEqual(fetched.type, .http)
        XCTAssertEqual(fetched.url, "https://api.example.com/data")
        XCTAssertEqual(fetched.method, "POST")
        XCTAssertEqual(fetched.body, "{\"page\": 1}")
        XCTAssertEqual(fetched.trigger, .manual)
        XCTAssertNil(fetched.cronExpression)
    }

    func testTaskUpdateDoesNotDuplicate() throws {
        var task = makeTask()
        try db.saveTask(task)

        task.enabled = false
        task.retryCount = 3
        task.timeoutSeconds = 60
        try db.saveTask(task)

        let fetched = try XCTUnwrap(try db.fetchTask(id: task.id))
        XCTAssertFalse(fetched.enabled)
        XCTAssertEqual(fetched.retryCount, 3)
        XCTAssertEqual(fetched.timeoutSeconds, 60)
        XCTAssertEqual(try db.fetchTasks().count, 1)
    }

    func testFetchTasksOrdersByCreatedAtDesc() throws {
        let older = makeTask(name: "旧任务")
        try db.saveTask(older)

        var newer = makeTask(name: "新任务")
        newer.createdAt = Date(timeIntervalSinceNow: 100)
        try db.saveTask(newer)

        let tasks = try db.fetchTasks()
        XCTAssertEqual(tasks.count, 2)
        XCTAssertEqual(tasks.first?.name, "新任务")
    }

    func testDeleteTaskReturnsFalseWhenMissing() throws {
        XCTAssertFalse(try db.deleteTask(id: UUID()))
    }

    // MARK: - Executions

    func testExecutionRoundTripAndUpdate() throws {
        let task = makeTask()
        try db.saveTask(task)

        var execution = makeExecution(taskId: task.id, status: .running)
        try db.saveExecution(execution)

        var fetched = try XCTUnwrap(try db.fetchExecutions(taskId: task.id).first)
        XCTAssertEqual(fetched.status, .running)
        XCTAssertNotNil(fetched.startedAt)
        XCTAssertNil(fetched.finishedAt)

        execution.status = .success
        execution.finishedAt = Date()
        execution.durationSeconds = 1.5
        execution.exitCode = 0
        execution.output = "hello"
        try db.saveExecution(execution)

        fetched = try XCTUnwrap(try db.fetchExecutions(taskId: task.id).first)
        XCTAssertEqual(fetched.status, .success)
        XCTAssertEqual(fetched.exitCode, 0)
        XCTAssertEqual(fetched.output, "hello")
        XCTAssertEqual(fetched.durationSeconds, 1.5)
        XCTAssertNotNil(fetched.finishedAt)
        XCTAssertEqual(try db.fetchExecutions(taskId: task.id).count, 1)
    }

    func testFetchExecutionsOrdersByStartedAtDescAndLimits() throws {
        let task = makeTask()
        try db.saveTask(task)

        let base = Date(timeIntervalSinceNow: -10_000)
        var executions: [ExecutionModel] = []
        for offset in 0..<5 {
            let execution = makeExecution(
                taskId: task.id, startedAt: base.addingTimeInterval(Double(offset)))
            executions.append(execution)
            try db.saveExecution(execution)
        }

        let limited = try db.fetchExecutions(taskId: task.id, limit: 3)
        XCTAssertEqual(limited.count, 3)
        XCTAssertEqual(limited.map(\.id), [executions[4].id, executions[3].id, executions[2].id])

        let global = try db.fetchExecutions(limit: 10)
        XCTAssertEqual(global.count, 5)
        XCTAssertEqual(global.map(\.id), executions.reversed().map(\.id))
    }

    func testDeleteTaskCascadesToExecutions() throws {
        let task = makeTask()
        try db.saveTask(task)
        try db.saveExecution(makeExecution(taskId: task.id))
        try db.saveExecution(makeExecution(taskId: task.id))

        XCTAssertTrue(try db.deleteTask(id: task.id))
        XCTAssertTrue(try db.fetchTasks().isEmpty)
        XCTAssertTrue(try db.fetchExecutions(taskId: task.id).isEmpty)
    }

    func testFetchRunningExecution() throws {
        let task = makeTask()
        try db.saveTask(task)
        try db.saveExecution(makeExecution(taskId: task.id, status: .running))
        try db.saveExecution(makeExecution(taskId: task.id, status: .success))

        let running = try db.fetchRunningExecution(taskId: task.id)
        XCTAssertEqual(running?.status, .running)
    }

    func testInterruptRunningExecutions() throws {
        let task = makeTask()
        try db.saveTask(task)
        try db.saveExecution(makeExecution(taskId: task.id, status: .running))
        try db.saveExecution(makeExecution(taskId: task.id, status: .success))

        let interrupted = try db.interruptRunningExecutions()
        XCTAssertEqual(interrupted, 1)

        let executions = try db.fetchExecutions(taskId: task.id)
        XCTAssertEqual(executions.filter { $0.status == .failed }.count, 1)
        XCTAssertEqual(executions.filter { $0.status == .success }.count, 1)
        let failed = try XCTUnwrap(executions.first { $0.status == .failed })
        XCTAssertTrue(failed.errorOutput?.contains("中断") == true)
        XCTAssertNotNil(failed.finishedAt)

        // 无 running 记录时幂等
        XCTAssertEqual(try db.interruptRunningExecutions(), 0)
    }
}
