import XCTest
@testable import TaskScheduler

final class ExecutionRunnerTests: XCTestCase {
    func testFailedExecutionRetriesUpToConfiguredCount() throws {
        let db = try DatabaseManager(inMemory: true)
        var task = TaskModel(name: "重试任务", type: .shell, command: "exit 7", trigger: .manual)
        task.retryCount = 2
        task.retryInterval = 1
        try db.saveTask(task)

        ExecutionRunner.start(task, database: db, triggerSource: "manual")

        // 首发 + 2 次重试（间隔 1s），留足余量
        let done = expectation(description: "retries done")
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) { done.fulfill() }
        wait(for: [done], timeout: 10)

        let executions = try db.fetchExecutions(taskId: task.id)
        XCTAssertEqual(executions.count, 3, "首发 + 2 次重试")
        XCTAssertEqual(executions.map(\.attempt), [3, 2, 1], "按开始时间倒序")
        XCTAssertTrue(executions.allSatisfy { $0.status == .failed })
        XCTAssertTrue(executions.allSatisfy { $0.exitCode == 7 })
    }

    func testSuccessDoesNotRetry() throws {
        let db = try DatabaseManager(inMemory: true)
        var task = TaskModel(name: "成功不重试", type: .shell, command: "echo ok", trigger: .manual)
        task.retryCount = 3
        task.retryInterval = 1
        try db.saveTask(task)

        ExecutionRunner.start(task, database: db, triggerSource: "manual")

        let done = expectation(description: "wait")
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { done.fulfill() }
        wait(for: [done], timeout: 6)

        let executions = try db.fetchExecutions(taskId: task.id)
        XCTAssertEqual(executions.count, 1)
        XCTAssertEqual(executions.first?.status, .success)
        XCTAssertEqual(executions.first?.attempt, 1)
    }

    func testRetryStopsWhenTaskDisabled() throws {
        let db = try DatabaseManager(inMemory: true)
        var task = TaskModel(name: "禁用不重试", type: .shell, command: "exit 1", trigger: .manual)
        task.retryCount = 2
        task.retryInterval = 1
        try db.saveTask(task)

        ExecutionRunner.start(task, database: db, triggerSource: "manual")
        // 首跑还没结束就禁用任务：重试前会重新读取最新定义，发现禁用即放弃
        var disabled = task
        disabled.enabled = false
        try db.saveTask(disabled)

        let done = expectation(description: "wait")
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { done.fulfill() }
        wait(for: [done], timeout: 6)

        XCTAssertEqual(try db.fetchExecutions(taskId: task.id).count, 1, "禁用后不再重试")
    }

    func testRunSyncDoesNotRetry() throws {
        let db = try DatabaseManager(inMemory: true)
        var task = TaskModel(name: "同步不重试", type: .shell, command: "exit 1", trigger: .manual)
        task.retryCount = 2
        task.retryInterval = 1
        try db.saveTask(task)

        let execution = ExecutionRunner.runSync(task, database: db, triggerSource: "mcp")
        XCTAssertEqual(execution.status, .failed)
        XCTAssertEqual(try db.fetchExecutions(taskId: task.id).count, 1, "quick_run 同步语义不自动重试")
    }

    func testRetryUsesFreshTaskDefinition() throws {
        let db = try DatabaseManager(inMemory: true)
        var task = TaskModel(name: "改命令后重试", type: .shell, command: "exit 1", trigger: .manual)
        task.retryCount = 1
        task.retryInterval = 1
        try db.saveTask(task)

        ExecutionRunner.start(task, database: db, triggerSource: "manual")
        // 重试间隔内把命令改成会成功的
        var fixed = task
        fixed.command = "echo fixed-on-retry"
        try db.saveTask(fixed)

        let done = expectation(description: "wait")
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { done.fulfill() }
        wait(for: [done], timeout: 6)

        let executions = try db.fetchExecutions(taskId: task.id)
        XCTAssertEqual(executions.count, 2)
        XCTAssertEqual(executions.first?.attempt, 2)
        XCTAssertEqual(executions.first?.status, .success, "重试应使用最新的任务定义")
        XCTAssertEqual(executions.first?.output?.trimmingCharacters(in: .whitespacesAndNewlines), "fixed-on-retry")
    }
}
