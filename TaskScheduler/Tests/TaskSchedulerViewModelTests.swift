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

    func testRunTaskRunningRecordInterruptedOnRestart() throws {
        let (vm, db) = try makeViewModel()
        vm.createTask(makeSleepTask(name: "长任务"))

        vm.runTask(vm.tasks[0])
        XCTAssertEqual(vm.executions.first?.status, .running)
        XCTAssertEqual(vm.executions.first?.triggerSource, "manual")

        // 模拟上次会话退出：运行记录归属一个已死的进程
        var stale = try XCTUnwrap(try db.fetchRunningExecution(taskId: vm.tasks[0].id))
        stale.ownerPid = 12345
        try db.saveExecution(stale)

        let relaunched = TaskSchedulerViewModel(database: db)
        XCTAssertEqual(relaunched.executions.first?.status, .failed)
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

    /// 复现用户报告的 bug：编辑保存后，视图层用旧对象触发执行，必须执行最新定义
    func testRunTaskUsesLatestTaskDefinition() throws {
        let (vm, _) = try makeViewModel()
        let task = TaskModel(name: "编辑后执行", type: .shell, command: "echo old-content", trigger: .manual)
        vm.createTask(task)

        var edited = task
        edited.command = "echo new-content"
        vm.updateTask(edited)

        // 故意传入编辑前的旧副本（模拟视图层持有过期对象）
        vm.runTask(task)

        let completed = expectation(description: "execution completes")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { completed.fulfill() }
        wait(for: [completed], timeout: 5)

        XCTAssertEqual(vm.executions.first?.status, .success)
        let output = vm.executions.first?.output ?? ""
        XCTAssertTrue(output.contains("new-content"))
        XCTAssertFalse(output.contains("old-content"))
    }

    func testRunTaskDeletedTaskRefuses() throws {
        let (vm, _) = try makeViewModel()
        let task = TaskModel(name: "将删除", type: .shell, command: "echo hi", trigger: .manual)
        vm.createTask(task)
        vm.deleteTask(task)

        vm.runTask(task)
        XCTAssertTrue(vm.executions.isEmpty)
        XCTAssertNotNil(vm.errorMessage)
    }

    // MARK: - 并发控制（T6）

    private func makeSleepTask(name: String) -> TaskModel {
        var task = TaskModel(name: name, type: .shell, command: "sleep 5", trigger: .manual)
        task.timeoutSeconds = 30
        return task
    }

    func testSameTaskSecondTriggerRejectedWhileRunning() throws {
        let (vm, _) = try makeViewModel()
        vm.createTask(makeSleepTask(name: "长任务"))

        vm.runTask(vm.tasks[0])
        XCTAssertEqual(vm.executions.count, 1)
        XCTAssertEqual(vm.executions.first?.status, .running)

        vm.runTask(vm.tasks[0])
        XCTAssertEqual(vm.executions.count, 1, "运行中的任务不应产生第二条执行记录")
        XCTAssertNotNil(vm.errorMessage, "拒绝触发时应提示用户")
    }

    func testSameTaskConcurrentAllowedWhenSettingEnabled() throws {
        let (vm, _) = try makeViewModel()
        vm.settings.allowConcurrentExecution = true
        vm.createTask(makeSleepTask(name: "可并发任务"))

        vm.runTask(vm.tasks[0])
        vm.runTask(vm.tasks[0])
        XCTAssertEqual(vm.executions.count, 2)
        XCTAssertEqual(vm.executions.filter { $0.status == .running }.count, 2)
    }

    func testDifferentTasksRunInParallel() throws {
        let (vm, _) = try makeViewModel()
        vm.createTask(makeSleepTask(name: "任务A"))
        vm.createTask(makeSleepTask(name: "任务B"))

        vm.runTask(vm.tasks[1])
        vm.runTask(vm.tasks[0])
        XCTAssertEqual(vm.executions.filter { $0.status == .running }.count, 2)
    }

    func testStaleRunningExecutionsMarkedFailedOnRestart() throws {
        let db = try DatabaseManager(inMemory: true)
        let first = TaskSchedulerViewModel(database: db)
        first.createTask(TaskModel(name: "中断任务", type: .shell, command: "echo", trigger: .manual))
        // 模拟上次会话（其他进程 PID）退出时执行被打断
        var stale = ExecutionModel(
            taskId: first.tasks[0].id, taskName: "中断任务",
            status: .running, triggerSource: "manual", startedAt: Date())
        stale.ownerPid = 12345
        try db.saveExecution(stale)

        let relaunched = TaskSchedulerViewModel(database: db)
        XCTAssertEqual(relaunched.executions.first?.status, .failed)
        XCTAssertTrue(relaunched.executions.first?.errorOutput?.contains("中断") == true)

        // 属于当前进程的运行记录（如并存的 MCP Server 触发）不应被清理
        var live = ExecutionModel(
            taskId: first.tasks[0].id, taskName: "中断任务",
            status: .running, triggerSource: "mcp", startedAt: Date())
        live.ownerPid = Int(ProcessInfo.processInfo.processIdentifier)
        try db.saveExecution(live)
        let again = TaskSchedulerViewModel(database: db)
        XCTAssertEqual(
            again.executions.first { $0.triggerSource == "mcp" }?.status, .running)
    }

    // MARK: - 定时调度（T9）

    private func minuteDate(_ hour: Int, _ minute: Int) -> Date {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        return Calendar.current.date(from: comps)!
    }

    func testCronTriggerFiresMatchingTask() throws {
        let (vm, db) = try makeViewModel()
        var task = TaskModel(name: "每分钟任务", type: .shell, command: "sleep 3", trigger: .cron, cronExpression: "* * * * *")
        task.timeoutSeconds = 30
        vm.createTask(task)

        vm.triggerDueCronTasks(at: minuteDate(10, 30))
        XCTAssertEqual(vm.executions.count, 1)
        XCTAssertEqual(vm.executions.first?.triggerSource, "cron")
        XCTAssertEqual(vm.executions.first?.status, .running)

        // 记录持久化（重启后 running 会被标记中断，但记录本身存在）
        let relaunched = TaskSchedulerViewModel(database: db)
        XCTAssertEqual(relaunched.executions.count, 1)
        XCTAssertEqual(relaunched.executions.first?.triggerSource, "cron")
    }

    func testCronTriggerSkipsNonMatchingMinute() throws {
        let (vm, _) = try makeViewModel()
        vm.createTask(TaskModel(name: "每天九点", type: .shell, command: "echo hi", trigger: .cron, cronExpression: "0 9 * * *"))

        vm.triggerDueCronTasks(at: minuteDate(10, 30))
        XCTAssertTrue(vm.executions.isEmpty)
    }

    func testCronTriggerSkipsDisabledAndManualTasks() throws {
        let (vm, _) = try makeViewModel()
        var disabled = TaskModel(name: "禁用", type: .shell, command: "echo", trigger: .cron, cronExpression: "* * * * *")
        disabled.enabled = false
        vm.createTask(disabled)
        vm.createTask(TaskModel(name: "手动", type: .shell, command: "echo", trigger: .manual))

        vm.triggerDueCronTasks(at: minuteDate(10, 30))
        XCTAssertTrue(vm.executions.isEmpty)
    }

    func testCronTriggerSilentWhenAlreadyRunning() throws {
        let (vm, _) = try makeViewModel()
        var task = TaskModel(name: "长任务", type: .shell, command: "sleep 5", trigger: .cron, cronExpression: "* * * * *")
        task.timeoutSeconds = 30
        vm.createTask(task)

        vm.triggerDueCronTasks(at: minuteDate(10, 30))
        vm.triggerDueCronTasks(at: minuteDate(10, 31))
        XCTAssertEqual(vm.executions.count, 1, "运行中时下一分钟的 cron 触发应被跳过")
        XCTAssertNil(vm.errorMessage, "cron 触发的跳过不应弹出错误提示")
    }

    func testCronTriggerSkipsInvalidExpression() throws {
        let (vm, _) = try makeViewModel()
        vm.createTask(TaskModel(name: "坏表达式", type: .shell, command: "echo", trigger: .cron, cronExpression: "not valid"))
        vm.triggerDueCronTasks(at: minuteDate(10, 30))
        XCTAssertTrue(vm.executions.isEmpty)
    }
}
