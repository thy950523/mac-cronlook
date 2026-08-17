import XCTest
@testable import TaskScheduler

final class TaskSchedulerViewModelTests: XCTestCase {
    private func makeViewModel() throws -> (TaskSchedulerViewModel, DatabaseManager) {
        let db = try DatabaseManager(inMemory: true)
        return (TaskSchedulerViewModel(database: db), db)
    }

    func testStartsEmpty() throws {
        let (vm, _) = try makeViewModel()
        XCTAssertTrue(vm.tasks.isEmpty)
        XCTAssertTrue(vm.executions.isEmpty)
        XCTAssertNil(vm.errorMessage)
    }

    func testCreatePersistsAcrossReload() throws {
        let (vm, db) = try makeViewModel()
        vm.createTask(TaskModel(name: "新任务", type: .shell, command: "echo hi", trigger: .manual))

        XCTAssertEqual(vm.tasks.count, 1)
        XCTAssertEqual(vm.tasks.first?.name, "新任务")

        // 模拟重启：用同一个数据库新建 ViewModel
        let relaunched = TaskSchedulerViewModel(database: db)
        XCTAssertEqual(relaunched.tasks.count, 1)
        XCTAssertEqual(relaunched.tasks.first?.name, "新任务")
        XCTAssertEqual(relaunched.tasks.first?.command, "echo hi")
    }

    func testUpdatePersists() throws {
        let (vm, db) = try makeViewModel()
        let task = TaskModel(name: "任务", type: .shell, command: "echo", trigger: .manual)
        vm.createTask(task)

        var edited = task
        edited.name = "改名后的任务"
        edited.command = "echo updated"
        vm.updateTask(edited)

        XCTAssertEqual(vm.tasks.first?.name, "改名后的任务")
        XCTAssertEqual(try db.fetchTask(id: task.id)?.command, "echo updated")
    }

    func testToggleEnabledPersists() throws {
        let (vm, db) = try makeViewModel()
        let task = TaskModel(name: "任务", type: .shell, command: "echo", trigger: .manual)
        vm.createTask(task)
        XCTAssertTrue(vm.tasks[0].enabled)

        vm.toggleTaskEnabled(vm.tasks[0])
        XCTAssertFalse(vm.tasks[0].enabled)

        // 模拟重启：用同一个数据库新建 ViewModel
        let relaunched = TaskSchedulerViewModel(database: db)
        XCTAssertFalse(relaunched.tasks[0].enabled)
    }

    func testDeleteRemovesFromDatabase() throws {
        let (vm, db) = try makeViewModel()
        let task = TaskModel(name: "任务", type: .shell, command: "echo", trigger: .manual)
        vm.createTask(task)
        vm.runTask(task)

        vm.deleteTask(task)
        XCTAssertTrue(vm.tasks.isEmpty)
        XCTAssertTrue(vm.executions.isEmpty)
        XCTAssertTrue(try db.fetchTasks().isEmpty)
        XCTAssertTrue(try db.fetchExecutions(limit: 10).isEmpty)
    }

    func testRunTaskRunningRecordPersists() throws {
        let (vm, db) = try makeViewModel()
        var task = TaskModel(name: "长任务", type: .shell, command: "sleep 30", trigger: .manual)
        task.timeoutSeconds = 60
        vm.createTask(task)

        vm.runTask(vm.tasks[0])
        XCTAssertEqual(vm.executions.first?.status, .running)
        XCTAssertEqual(vm.executions.first?.triggerSource, "manual")

        // 运行中的记录在重启后仍可加载（后台 sleep 30 尚未结束）
        let relaunched = TaskSchedulerViewModel(database: db)
        XCTAssertEqual(relaunched.executions.first?.status, .running)
    }

    func testRunTaskExecutesRealScriptAndRecordsResult() throws {
        let (vm, _) = try makeViewModel()
        var task = TaskModel(name: "回显", type: .shell, command: "echo real-output", trigger: .manual)
        task.timeoutSeconds = 10
        vm.createTask(task)

        vm.runTask(vm.tasks[0])
        XCTAssertEqual(vm.executions.first?.status, .running)

        let completed = expectation(description: "execution completes")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { completed.fulfill() }
        wait(for: [completed], timeout: 5)

        let execution = try XCTUnwrap(vm.executions.first)
        XCTAssertEqual(execution.status, .success)
        XCTAssertEqual(execution.exitCode, 0)
        XCTAssertEqual(execution.output?.trimmingCharacters(in: .whitespacesAndNewlines), "real-output")
        XCTAssertNotNil(execution.finishedAt)
        XCTAssertGreaterThan(execution.durationSeconds, 0)
    }

    func testRunTaskHTTPFailsUntilEngineReady() throws {
        let (vm, _) = try makeViewModel()
        let task = TaskModel(
            name: "HTTP 任务", type: .http,
            url: "https://example.com", method: "GET", trigger: .manual)
        vm.createTask(task)

        vm.runTask(vm.tasks[0])
        XCTAssertEqual(vm.executions.first?.status, .failed)
        XCTAssertNotNil(vm.executions.first?.errorOutput)
        XCTAssertNotNil(vm.executions.first?.finishedAt)
    }
}
