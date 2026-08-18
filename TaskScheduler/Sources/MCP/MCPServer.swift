import Foundation

/// MCP stdio Server：按行读取 JSON-RPC 2.0 消息并应答。
/// 兼容 protocolVersion 2024-11-05 / 2025-03-26 / 2025-06-18。
/// stdout 只输出协议消息（禁用缓冲），诊断信息一律走 stderr。
final class MCPServer {
    private let service: MCPService

    init(service: MCPService) {
        self.service = service
    }

    /// 阻塞运行 stdio 主循环（进程入口，T13 的 CLI 模式调用）
    func run() {
        setvbuf(stdout, nil, _IOLBF, 0)
        while let line = readLine() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            if let response = handle(line: trimmed) {
                FileHandle.standardOutput.write((response + "\n").data(using: .utf8)!)
            }
        }
    }

    /// 处理单条 JSON-RPC 消息，返回应答 JSON；通知或无法应答时返回 nil
    func handle(line: String) -> String? {
        guard let data = line.data(using: .utf8),
              let message = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return Self.encode(id: NSNull(), error: (code: -32700, message: "Parse error"))
        }

        let id = message["id"]
        guard let method = message["method"] as? String else {
            if id != nil {
                return Self.encode(id: id ?? NSNull(), error: (code: -32600, message: "Invalid Request"))
            }
            return nil
        }
        let params = message["params"] as? [String: Any] ?? [:]

        switch method {
        case "initialize":
            let requested = params["protocolVersion"] as? String ?? "2024-11-05"
            let version = Self.supportedVersions.contains(requested) ? requested : "2024-11-05"
            return Self.encode(id: id, result: [
                "protocolVersion": version,
                "capabilities": ["tools": ["listChanged": false]],
                "serverInfo": ["name": "TaskScheduler", "version": "1.0.0"],
            ])

        case "notifications/initialized", "notifications/cancelled", "notifications/progress":
            return nil

        case "ping":
            return Self.encode(id: id, result: [:])

        case "tools/list":
            return Self.encode(id: id, result: ["tools": Self.toolCatalog.map(\.definition)])

        case "tools/call":
            let name = params["name"] as? String ?? ""
            let arguments = params["arguments"] as? [String: Any] ?? [:]
            do {
                let text = try service.callTool(name: name, arguments: arguments)
                return Self.encode(id: id, result: [
                    "content": [["type": "text", "text": text]],
                    "isError": false,
                ])
            } catch let error as MCPService.MCPError {
                return Self.encode(id: id, result: [
                    "content": [["type": "text", "text": error.message]],
                    "isError": true,
                ])
            } catch {
                return Self.encode(id: id, result: [
                    "content": [["type": "text", "text": "工具执行失败：\(error)"]],
                    "isError": true,
                ])
            }

        default:
            if id != nil {
                return Self.encode(id: id ?? NSNull(), error: (code: -32601, message: "Method not found: \(method)"))
            }
            return nil
        }
    }

    // MARK: - 协议编码

    private static let supportedVersions = ["2024-11-05", "2025-03-26", "2025-06-18"]

    private static func encode(id: Any?, result: [String: Any]) -> String? {
        var response: [String: Any] = ["jsonrpc": "2.0", "id": id ?? NSNull()]
        response["result"] = result
        return jsonString(response)
    }

    private static func encode(id: Any?, error: (code: Int, message: String)) -> String? {
        var response: [String: Any] = ["jsonrpc": "2.0", "id": id ?? NSNull()]
        response["error"] = ["code": error.code, "message": error.message]
        return jsonString(response)
    }

    static func jsonString(_ object: [String: Any]) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    // MARK: - 工具目录

    struct ToolSpec {
        let name: String
        let description: String
        let properties: [String: Any]
        let required: [String]

        var definition: [String: Any] {
            [
                "name": name,
                "description": description,
                "inputSchema": [
                    "type": "object",
                    "properties": properties,
                    "required": required,
                ],
            ]
        }
    }

    static let toolCatalog: [ToolSpec] = [
        ToolSpec(
            name: "task_create",
            description: "注册一个新任务（Shell/Python/HTTP），之后可反复触发执行",
            properties: [
                "name": ["type": "string", "description": "任务名称"],
                "description": ["type": "string", "description": "任务描述（可选）"],
                "type": ["type": "string", "enum": ["shell", "python", "http"], "description": "任务类型，默认 shell"],
                "command": ["type": "string", "description": "脚本内容（shell/python 类型）"],
                "interpreter": ["type": "string", "description": "解释器：bash/zsh/python3/node（可选）"],
                "url": ["type": "string", "description": "请求地址（http 类型）"],
                "method": ["type": "string", "enum": ["GET", "POST", "PUT", "DELETE", "PATCH"], "description": "HTTP 方法，默认 GET"],
                "headers": ["type": "object", "description": "请求头键值对（http 类型，可选）"],
                "body": ["type": "string", "description": "请求体（http 类型，可选）"],
                "trigger": ["type": "string", "enum": ["manual", "cron"], "description": "触发方式，默认 manual"],
                "cronExpression": ["type": "string", "description": "5 段式 cron（trigger=cron 时必填），如 */15 * * * *"],
                "timeoutSeconds": ["type": "integer", "description": "超时秒数，默认 300"],
            ],
            required: ["name"]),
        ToolSpec(
            name: "task_list",
            description: "获取全部任务列表",
            properties: [
                "includeDisabled": ["type": "boolean", "description": "是否包含已禁用任务，默认 true"],
            ],
            required: []),
        ToolSpec(
            name: "task_get",
            description: "获取单个任务详情及其最近 10 次执行记录",
            properties: ["taskId": ["type": "string", "description": "任务 ID"]],
            required: ["taskId"]),
        ToolSpec(
            name: "task_update",
            description: "更新任务字段（只传需要修改的）",
            properties: [
                "taskId": ["type": "string", "description": "任务 ID"],
                "name": ["type": "string"],
                "description": ["type": "string"],
                "command": ["type": "string"],
                "url": ["type": "string"],
                "method": ["type": "string"],
                "headers": ["type": "object"],
                "body": ["type": "string"],
                "enabled": ["type": "boolean", "description": "启用/禁用任务"],
                "cronExpression": ["type": "string"],
                "timeoutSeconds": ["type": "integer"],
                "retryCount": ["type": "integer"],
            ],
            required: ["taskId"]),
        ToolSpec(
            name: "task_delete",
            description: "删除任务及其全部执行记录（不可撤销）",
            properties: ["taskId": ["type": "string", "description": "任务 ID"]],
            required: ["taskId"]),
        ToolSpec(
            name: "task_run",
            description: "触发任务后台执行，立即返回 executionId，用 execution_get 轮询结果",
            properties: ["taskId": ["type": "string", "description": "任务 ID"]],
            required: ["taskId"]),
        ToolSpec(
            name: "execution_get",
            description: "查询单次执行记录（状态、输出、退出码等）",
            properties: ["executionId": ["type": "string", "description": "执行 ID"]],
            required: ["executionId"]),
        ToolSpec(
            name: "execution_list",
            description: "查询执行历史（可按任务过滤）",
            properties: [
                "taskId": ["type": "string", "description": "按任务过滤（可选）"],
                "limit": ["type": "integer", "description": "返回条数，默认 10，最大 100"],
            ],
            required: []),
        ToolSpec(
            name: "quick_run",
            description: "一行命令：创建任务并同步执行，直接返回输出与状态（适合临时脚本）",
            properties: [
                "name": ["type": "string", "description": "任务名称"],
                "command": ["type": "string", "description": "Shell 命令"],
                "interpreter": ["type": "string", "description": "解释器，默认 bash"],
                "timeoutSeconds": ["type": "integer", "description": "超时秒数，默认 300"],
            ],
            required: ["name", "command"]),
    ]
}
