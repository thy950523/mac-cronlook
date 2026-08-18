import Foundation

// MARK: - Data Models

enum TaskType: String, CaseIterable, Identifiable, Codable {
    case shell = "shell"
    case python = "python"
    case http = "http"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .shell: return "Shell 脚本"
        case .python: return "Python"
        case .http: return "HTTP 请求"
        }
    }

    var icon: String {
        switch self {
        case .shell: return "terminal.fill"
        case .python: return "chevron.left.forwardslash.chevron.right"
        case .http: return "network"
        }
    }

    var color: Color {
        switch self {
        case .shell: return DesignToken.Colors.typeScript
        case .python: return DesignToken.Colors.typePython
        case .http: return DesignToken.Colors.typeHTTP
        }
    }
}

import SwiftUI

enum TriggerType: String, CaseIterable, Identifiable, Codable {
    case manual = "manual"
    case cron = "cron"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .manual: return "手动触发"
        case .cron: return "定时触发"
        }
    }

    var icon: String {
        switch self {
        case .manual: return "hand.tap.fill"
        case .cron: return "clock.fill"
        }
    }
}

enum ExecutionStatus: String, CaseIterable, Identifiable, Codable {
    case pending = "pending"
    case running = "running"
    case success = "success"
    case failed = "failed"
    case timeout = "timeout"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .pending: return "等待中"
        case .running: return "运行中"
        case .success: return "成功"
        case .failed: return "失败"
        case .timeout: return "超时"
        }
    }

    var icon: String {
        switch self {
        case .pending: return "clock"
        case .running: return "play.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .failed: return "xmark.circle.fill"
        case .timeout: return "exclamationmark.triangle.fill"
        }
    }

    var color: Color {
        switch self {
        case .pending: return DesignToken.Colors.statusPending
        case .running: return DesignToken.Colors.statusRunning
        case .success: return DesignToken.Colors.statusSuccess
        case .failed: return DesignToken.Colors.statusFailed
        case .timeout: return DesignToken.Colors.statusWarning
        }
    }
}

struct TaskModel: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var description: String?
    var type: TaskType
    var command: String?
    var scriptInterpreter: String?
    var url: String?
    var method: String?
    var headers: [String: String]?
    var body: String?
    var trigger: TriggerType
    var cronExpression: String?
    var enabled: Bool = true
    var timeoutSeconds: Int = 300
    var retryCount: Int = 0
    var retryInterval: Int = 60
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    /// 数据库列名，与设计文档的 SQLite schema 对齐
    enum CodingKeys: String, CodingKey {
        case id, name, description, type, command
        case scriptInterpreter = "script_interpreter"
        case url, method, headers, body
        case trigger = "trigger_type"
        case cronExpression = "cron_expression"
        case enabled
        case timeoutSeconds = "timeout_seconds"
        case retryCount = "retry_count"
        case retryInterval = "retry_interval"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    static func == (lhs: TaskModel, rhs: TaskModel) -> Bool {
        lhs.id == rhs.id
    }
}

struct ExecutionModel: Identifiable, Codable {
    var id: UUID = UUID()
    var taskId: UUID
    var taskName: String
    var status: ExecutionStatus
    var triggerSource: String
    var startedAt: Date?
    var finishedAt: Date?
    var durationSeconds: Double = 0
    var exitCode: Int?
    var output: String?
    var errorOutput: String?
    var httpStatusCode: Int?
    var httpResponseBody: String?
    /// 创建该执行的进程 PID：GUI 与 MCP Server 共用一库，
    /// 用于重启时只清理"确实已死"的运行中记录（owner_pid 为空视为历史遗留，同样清理）
    var ownerPid: Int? = Int(ProcessInfo.processInfo.processIdentifier)
    /// 第几次尝试：1 为首发，>1 表示失败后的自动重试
    var attempt: Int = 1

    /// 数据库列名，与设计文档的 SQLite schema 对齐
    enum CodingKeys: String, CodingKey {
        case id
        case taskId = "task_id"
        case taskName = "task_name"
        case status
        case triggerSource = "trigger_source"
        case startedAt = "started_at"
        case finishedAt = "finished_at"
        case durationSeconds = "duration_seconds"
        case exitCode = "exit_code"
        case output
        case errorOutput = "error_output"
        case httpStatusCode = "http_status_code"
        case httpResponseBody = "http_response_body"
        case ownerPid = "owner_pid"
        case attempt
    }
}

struct AppSettings: Codable {
    var allowConcurrentExecution: Bool = false
    var defaultTimeoutSeconds: Int = 300
    var notifyOnFailure: Bool = true
    var notifyOnSuccess: Bool = false
    var notifyOnMissedCron: Bool = false
    var historyRetentionDays: Int = 30
    var logRetentionDays: Int = 7
    var autoCleanupOnLaunch: Bool = true
}
