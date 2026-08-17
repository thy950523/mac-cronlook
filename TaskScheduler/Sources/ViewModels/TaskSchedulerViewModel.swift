import Foundation
import SwiftUI

// MARK: - ViewModels

@Observable
class TaskSchedulerViewModel {
    var tasks: [TaskModel] = []
    var executions: [ExecutionModel] = []
    var settings: AppSettings = AppSettings()
    var selectedTask: TaskModel?
    var isLoading = false
    var mcpConnected = true
    var mcpConnectedClients = 2

    var selectedSidebarItem: SidebarItem = .tasks

    enum SidebarItem: String, CaseIterable {
        case tasks = "任务"
        case executions = "历史"
        case settings = "设置"
        case mcpStatus = "MCP"
    }

    // MARK: - Computed

    var enabledTasks: [TaskModel] {
        tasks.filter { $0.enabled }
    }

    var disabledTasks: [TaskModel] {
        tasks.filter { !$0.enabled }
    }

    var runningExecutions: [ExecutionModel] {
        executions.filter { $0.status == .running }
    }

    var successRate: Double {
        let completed = executions.filter { $0.status == .success || $0.status == .failed }
        guard !completed.isEmpty else { return 0 }
        let successes = Double(completed.filter { $0.status == .success }.count)
        return successes / Double(completed.count) * 100
    }

    // MARK: - Sample Data

    func loadSampleData() {
        tasks = [
            TaskModel(
                name: "定时抓取天气数据",
                description: "每天定时抓取北京天气信息",
                type: .shell,
                command: "curl -s https://wttr.in/Beijing?format=3",
                scriptInterpreter: "bash",
                trigger: .cron,
                cronExpression: "*/15 * * * *",
                enabled: true
            ),
            TaskModel(
                name: "API 健康检查",
                description: "检查核心 API 可用性",
                type: .http,
                url: "https://api.example.com/health",
                method: "GET",
                trigger: .manual,
                enabled: true
            ),
            TaskModel(
                name: "旧数据清理脚本",
                description: "清理 30 天前的临时文件",
                type: .python,
                command: "import os\nimport time\n# cleanup logic here",
                scriptInterpreter: "python3",
                trigger: .cron,
                cronExpression: "0 2 * * *",
                enabled: false
            ),
            TaskModel(
                name: "每日报告生成",
                description: "生成业务数据日报",
                type: .shell,
                command: "python3 /scripts/generate_report.py",
                scriptInterpreter: "bash",
                trigger: .cron,
                cronExpression: "0 9 * * 1-5",
                enabled: true
            )
        ]

        let calendar = Calendar.current
        let now = Date()

        executions = [
            ExecutionModel(
                taskId: tasks[0].id,
                taskName: "定时抓取天气数据",
                status: .success,
                triggerSource: "cron",
                startedAt: calendar.date(byAdding: .minute, value: -15, to: now),
                finishedAt: calendar.date(byAdding: .minute, value: -14, to: now),
                durationSeconds: 2.1,
                exitCode: 0,
                output: "Beijing: +28°C, Partly cloudy, Wind 12 km/h"
            ),
            ExecutionModel(
                taskId: tasks[0].id,
                taskName: "定时抓取天气数据",
                status: .success,
                triggerSource: "cron",
                startedAt: calendar.date(byAdding: .minute, value: -30, to: now),
                finishedAt: calendar.date(byAdding: .minute, value: -29, to: now),
                durationSeconds: 1.8,
                exitCode: 0,
                output: "Beijing: +27°C, Clear, Wind 8 km/h"
            ),
            ExecutionModel(
                taskId: tasks[1].id,
                taskName: "API 健康检查",
                status: .failed,
                triggerSource: "manual",
                startedAt: calendar.date(byAdding: .minute, value: -45, to: now),
                finishedAt: calendar.date(byAdding: .minute, value: -44, to: now),
                durationSeconds: 1.2,
                exitCode: 1,
                errorOutput: "curl: (7) Failed to connect to api.example.com port 443"
            ),
            ExecutionModel(
                taskId: tasks[0].id,
                taskName: "定时抓取天气数据",
                status: .failed,
                triggerSource: "cron",
                startedAt: calendar.date(byAdding: .hour, value: -1, to: now),
                finishedAt: calendar.date(byAdding: .hour, value: -1, to: now),
                durationSeconds: 5.0,
                exitCode: 1,
                errorOutput: "curl: (6) Could not resolve host: wttr.in"
            )
        ]
    }

    // MARK: - Actions

    func createTask(_ task: TaskModel) {
        var newTask = task
        newTask.createdAt = Date()
        newTask.updatedAt = Date()
        tasks.append(newTask)
    }

    func updateTask(_ task: TaskModel) {
        if let index = tasks.firstIndex(where: { $0.id == task.id }) {
            var updated = task
            updated.updatedAt = Date()
            tasks[index] = updated
        }
    }

    func deleteTask(_ task: TaskModel) {
        tasks.removeAll { $0.id == task.id }
        executions.removeAll { $0.taskId == task.id }
        if selectedTask?.id == task.id {
            selectedTask = nil
        }
    }

    func toggleTaskEnabled(_ task: TaskModel) {
        if let index = tasks.firstIndex(where: { $0.id == task.id }) {
            tasks[index].enabled.toggle()
            tasks[index].updatedAt = Date()
        }
    }

    func runTask(_ task: TaskModel) {
        let execution = ExecutionModel(
            taskId: task.id,
            taskName: task.name,
            status: .running,
            triggerSource: "manual",
            startedAt: Date()
        )
        executions.insert(execution, at: 0)

        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            if let index = self?.executions.firstIndex(where: { $0.id == execution.id }) {
                self?.executions[index].status = .success
                self?.executions[index].finishedAt = Date()
                self?.executions[index].exitCode = 0
                self?.executions[index].output = "Task executed successfully"
            }
        }
    }

    func executionsForTask(_ task: TaskModel) -> [ExecutionModel] {
        executions.filter { $0.taskId == task.id }
    }

    func groupedExecutions() -> [(String, [ExecutionModel])] {
        let formatter = DateFormatter()
        formatter.dateFormat = "M月d日"
        let grouped = Dictionary(grouping: executions) { formatter.string(from: $0.startedAt ?? Date()) }
        return grouped.sorted { lhs, rhs in
            let formatter = DateFormatter()
            formatter.dateFormat = "M月d日"
            guard let d1 = formatter.date(from: lhs.key),
                  let d2 = formatter.date(from: rhs.key) else { return false }
            return d1 > d2
        }
    }
}
