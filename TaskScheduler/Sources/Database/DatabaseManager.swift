import Foundation
import GRDB

// MARK: - GRDB Record 映射

extension TaskModel: FetchableRecord, PersistableRecord {
    static let databaseTableName = "tasks"
}

extension ExecutionModel: FetchableRecord, PersistableRecord {
    static let databaseTableName = "executions"
}

// MARK: - DatabaseManager

/// SQLite 持久层：建库、迁移和任务/执行记录的 CRUD。
/// 所有访问经 DatabaseQueue 串行化，线程安全。
final class DatabaseManager {
    private let dbQueue: DatabaseQueue

    /// 数据库默认位置：~/Library/Application Support/CronRelay/cronrelay.sqlite
    static func defaultDatabaseURL() throws -> URL {
        let appSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = appSupport.appendingPathComponent("CronRelay", isDirectory: true)
        let fm = FileManager.default

        // 一次性迁移：从旧版 TaskScheduler 目录/文件名搬到 CronRelay
        // 1) 旧目录整体搬成新目录
        if !fm.fileExists(atPath: directory.path) {
            let legacyDir = appSupport.appendingPathComponent("TaskScheduler", isDirectory: true)
            if fm.fileExists(atPath: legacyDir.path) {
                try? fm.moveItem(at: legacyDir, to: directory)
            }
        }
        // 2) 目录里若还是旧文件名 taskscheduler.sqlite，改名为 cronrelay.sqlite（连同 -wal/-shm）
        let legacyDB = directory.appendingPathComponent("taskscheduler.sqlite")
        let targetDB = directory.appendingPathComponent("cronrelay.sqlite")
        if fm.fileExists(atPath: legacyDB.path) && !fm.fileExists(atPath: targetDB.path) {
            for suffix in ["", "-wal", "-shm"] {
                let old = directory.appendingPathComponent("taskscheduler.sqlite\(suffix)")
                guard fm.fileExists(atPath: old.path) else { continue }
                let new = directory.appendingPathComponent("cronrelay.sqlite\(suffix)")
                try? fm.moveItem(at: old, to: new)
            }
        }

        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        return targetDB
    }

    convenience init(url: URL) throws {
        var config = Configuration()
        // GUI 与 MCP Server 两个进程会同时读写：WAL + 忙等待，避免 database is locked
        config.busyMode = .timeout(5)
        config.prepareDatabase { db in
            try db.execute(sql: "PRAGMA journal_mode=WAL")
        }
        try self.init(queue: DatabaseQueue(path: url.path, configuration: config))
    }

    /// - Parameter inMemory: true 时使用内存数据库（测试用），默认使用 defaultDatabaseURL()
    convenience init(inMemory: Bool = false) throws {
        if inMemory {
            try self.init(queue: DatabaseQueue())
        } else {
            try self.init(url: DatabaseManager.defaultDatabaseURL())
        }
    }

    private init(queue: DatabaseQueue) throws {
        dbQueue = queue
        try migrator.migrate(dbQueue)
    }

    // MARK: - Migrations

    private var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1_createTasksAndExecutions") { db in
            try db.create(table: "tasks") { t in
                t.column("id", .text).primaryKey()
                t.column("name", .text).notNull()
                t.column("description", .text)
                t.column("type", .text).notNull()
                t.column("command", .text)
                t.column("script_interpreter", .text)
                t.column("url", .text)
                t.column("method", .text)
                t.column("headers", .text)
                t.column("body", .text)
                t.column("trigger_type", .text).notNull()
                t.column("cron_expression", .text)
                t.column("enabled", .boolean).notNull().defaults(to: true)
                t.column("timeout_seconds", .integer).notNull().defaults(to: 300)
                t.column("retry_count", .integer).notNull().defaults(to: 0)
                t.column("retry_interval", .integer).notNull().defaults(to: 60)
                t.column("created_at", .datetime).notNull()
                t.column("updated_at", .datetime).notNull()
            }
            try db.create(table: "executions") { t in
                t.column("id", .text).primaryKey()
                t.column("task_id", .text).notNull()
                    .references("tasks", onDelete: .cascade)
                t.column("task_name", .text).notNull()
                t.column("status", .text).notNull()
                t.column("trigger_source", .text).notNull()
                t.column("started_at", .datetime)
                t.column("finished_at", .datetime)
                t.column("duration_seconds", .double).notNull().defaults(to: 0)
                t.column("exit_code", .integer)
                t.column("output", .text)
                t.column("error_output", .text)
                t.column("http_status_code", .integer)
                t.column("http_response_body", .text)
            }
            try db.create(index: "idx_executions_task_id", on: "executions", columns: ["task_id"])
            try db.create(index: "idx_executions_status", on: "executions", columns: ["status"])
            try db.create(index: "idx_tasks_enabled", on: "tasks", columns: ["enabled"])
        }
        // v2: 执行记录归属进程标记（多进程共存时只清理确实已死的运行记录）
        migrator.registerMigration("v2_execution_owner_pid") { db in
            try db.alter(table: "executions") { t in
                t.add(column: "owner_pid", .integer)
            }
        }
        // v3: 重试次数标记（1=首发，>1=自动重试）
        migrator.registerMigration("v3_execution_attempt") { db in
            try db.alter(table: "executions") { t in
                t.add(column: "attempt", .integer).notNull().defaults(to: 1)
            }
        }
        return migrator
    }

    // MARK: - Tasks

    @discardableResult
    func saveTask(_ task: TaskModel) throws -> TaskModel {
        try dbQueue.write { db in
            try task.save(db)
            return task
        }
    }

    func fetchTasks() throws -> [TaskModel] {
        try dbQueue.read { db in
            try TaskModel
                .order(Column("created_at").desc, Column("name"))
                .fetchAll(db)
        }
    }

    func fetchTask(id: UUID) throws -> TaskModel? {
        try dbQueue.read { db in
            try TaskModel.fetchOne(db, key: id)
        }
    }

    /// 删除任务，其执行记录由外键级联删除
    @discardableResult
    func deleteTask(id: UUID) throws -> Bool {
        try dbQueue.write { db in
            try TaskModel.deleteOne(db, key: id)
        }
    }

    // MARK: - Executions

    @discardableResult
    func saveExecution(_ execution: ExecutionModel) throws -> ExecutionModel {
        try dbQueue.write { db in
            try execution.save(db)
            return execution
        }
    }

    func fetchExecutions(limit: Int = 100) throws -> [ExecutionModel] {
        try dbQueue.read { db in
            try ExecutionModel
                .order(Column("started_at").desc)
                .limit(limit)
                .fetchAll(db)
        }
    }

    func fetchExecutions(taskId: UUID, limit: Int = 50) throws -> [ExecutionModel] {
        try dbQueue.read { db in
            try ExecutionModel
                .filter(Column("task_id") == taskId)
                .order(Column("started_at").desc)
                .limit(limit)
                .fetchAll(db)
        }
    }

    func fetchExecutions(triggerSource: String, limit: Int = 10) throws -> [ExecutionModel] {
        try dbQueue.read { db in
            try ExecutionModel
                .filter(Column("trigger_source") == triggerSource)
                .order(Column("started_at").desc)
                .limit(limit)
                .fetchAll(db)
        }
    }

    func countExecutions(triggerSource: String) throws -> Int {
        try dbQueue.read { db in
            try ExecutionModel
                .filter(Column("trigger_source") == triggerSource)
                .fetchCount(db)
        }
    }

    func fetchExecution(id: UUID) throws -> ExecutionModel? {
        try dbQueue.read { db in
            try ExecutionModel.fetchOne(db, key: id)
        }
    }

    /// 某任务当前是否有运行中的执行
    func fetchRunningExecution(taskId: UUID) throws -> ExecutionModel? {
        try dbQueue.read { db in
            try ExecutionModel
                .filter(Column("task_id") == taskId && Column("status") == ExecutionStatus.running.rawValue)
                .fetchOne(db)
        }
    }

    /// 把不属于存活进程的 running 记录标记为失败。
    /// owner_pid 为当前进程的记录不动（可能属于仍在运行的其他进程，如 MCP Server）；
    /// owner_pid 为空的历史遗留记录视为已死。
    @discardableResult
    func interruptRunningExecutions(exceptOwnerPID pid: Int32) throws -> Int {
        try dbQueue.write { db in
            try ExecutionModel
                .filter(
                    Column("status") == ExecutionStatus.running.rawValue
                        && (Column("owner_pid") == nil || Column("owner_pid") != Int(pid)))
                .updateAll(db, [
                    Column("status").set(to: ExecutionStatus.failed.rawValue),
                    Column("error_output").set(to: "所属进程已退出，执行被中断，结果未记录"),
                    Column("finished_at").set(to: Date()),
                ])
        }
    }
}
