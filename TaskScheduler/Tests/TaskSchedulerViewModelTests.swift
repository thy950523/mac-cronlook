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

    func testRunTaskRecordsExecution() throws {
        let (vm, db) = try makeViewModel()
        let task = TaskModel(name: "任务", type: .shell, command: "echo", trigger: .manual)
        vm.createTask(task)

        vm.runTask(task)
        XCTAssertEqual(vm.executions.count, 1)
        XCTAssertEqual(vm.executions.first?.status, .running)
        XCTAssertEqual(vm.executions.first?.triggerSource, "manual")

        // 运行中的记录在重启后仍可加载（真实引擎就绪前执行结果为模拟）
        let relaunched = TaskSchedulerViewModel(database: db)
        XCTAssertEqual(relaunched.executions.count, 1)
        XCTAssertEqual(relaunched.executions.first?.status, .running)
    }
}
