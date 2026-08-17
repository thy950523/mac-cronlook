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
