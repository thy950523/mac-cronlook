import XCTest
@testable import TaskScheduler

final class MCPServerTests: XCTestCase {
    private var server: MCPServer!
    private var db: DatabaseManager!

    override func setUpWithError() throws {
        db = try DatabaseManager(inMemory: true)
        server = MCPServer(service: MCPService(database: db))
    }

    // MARK: - 辅助

    private func request(_ method: String, params: [String: Any] = [:], id: Any = 1) throws -> [String: Any] {
        var message: [String: Any] = ["jsonrpc": "2.0", "id": id, "method": method]
        if !params.isEmpty { message["params"] = params }
        let line = try XCTUnwrap(MCPServer.jsonString(message))
        let response = try XCTUnwrap(server.handle(line: line))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(response.utf8)) as? [String: Any])
    }

    private func callTool(_ name: String, _ arguments: [String: Any]) throws -> (text: String, isError: Bool) {
        let response = try request("tools/call", params: ["name": name, "arguments": arguments])
        let result = try XCTUnwrap(response["result"] as? [String: Any])
        let content = try XCTUnwrap(result["content"] as? [[String: Any]])
        let text = try XCTUnwrap(content.first?["text"] as? String)
        return (text, result["isError"] as? Bool ?? false)
    }

    private func parseJSON(_ text: String) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    // MARK: - 协议层

    func testInitialize() throws {
        let response = try request("initialize", params: ["protocolVersion": "2025-03-26"])
        XCTAssertEqual(response["id"] as? Int, 1)
        let result = try XCTUnwrap(response["result"] as? [String: Any])
        XCTAssertEqual(result["protocolVersion"] as? String, "2025-03-26")
        let info = try XCTUnwrap(result["serverInfo"] as? [String: Any])
        XCTAssertEqual(info["name"] as? String, "TaskScheduler")
        let capabilities = try XCTUnwrap(result["capabilities"] as? [String: Any])
        XCTAssertNotNil(capabilities["tools"])
    }

    func testToolsListExposesNineTools() throws {
        let response = try request("tools/list")
        let result = try XCTUnwrap(response["result"] as? [String: Any])
        let tools = try XCTUnwrap(result["tools"] as? [[String: Any]])
        XCTAssertEqual(tools.count, 9)
        XCTAssertEqual(
            Set(tools.compactMap { $0["name"] as? String }),
            ["task_create", "task_list", "task_get", "task_update", "task_delete",
             "task_run", "execution_get", "execution_list", "quick_run"])
        for tool in tools {
            XCTAssertNotNil(tool["inputSchema"], "\(tool["name"] ?? "") 缺少 inputSchema")
            XCTAssertNotNil(tool["description"])
        }
    }

    func testNotificationHasNoResponse() {
        XCTAssertNil(server.handle(line: #"{"jsonrpc":"2.0","method":"notifications/initialized"}"#))
    }

    func testUnknownMethodReturnsError() throws {
        let response = try request("resources/list")
        let error = try XCTUnwrap(response["error"] as? [String: Any])
        XCTAssertEqual(error["code"] as? Int, -32601)
    }

    func testMalformedJSONReturnsParseError() throws {
        let responseText = try XCTUnwrap(server.handle(line: "{这不是 JSON"))
        let response = try parseJSON(responseText)
        let error = try XCTUnwrap(response["error"] as? [String: Any])
        XCTAssertEqual(error["code"] as? Int, -32700)
    }

    // MARK: - 任务管理工具

    func testTaskLifecycle() throws {
        let created = try parseJSON(try callTool("task_create", [
            "name": "MCP 任务", "type": "shell",
            "command": "echo hi", "trigger": "cron", "cronExpression": "*/15 * * * *",
        ]).text)
        XCTAssertEqual(created["status"] as? String, "created")
        let taskId = try XCTUnwrap(created["taskId"] as? String)

        let list = try parseJSON(try callTool("task_list", [:]).text)
        XCTAssertEqual(list["count"] as? Int, 1)
        let tasks = try XCTUnwrap(list["tasks"] as? [[String: Any]])
        XCTAssertEqual(tasks[0]["name"] as? String, "MCP 任务")
        XCTAssertEqual(tasks[0]["trigger"] as? String, "cron")

        let detail = try parseJSON(try callTool("task_get", ["taskId": taskId]).text)
        let task = try XCTUnwrap(detail["task"] as? [String: Any])
        XCTAssertEqual(task["cronExpression"] as? String, "*/15 * * * *")

        let updated = try parseJSON(try callTool("task_update", ["taskId": taskId, "enabled": false]).text)
        XCTAssertEqual(updated["status"] as? String, "updated")
        let after = try parseJSON(try callTool("task_get", ["taskId": taskId]).text)
        XCTAssertEqual((after["task"] as? [String: Any])?["enabled"] as? Bool, false)

        let deleted = try parseJSON(try callTool("task_delete", ["taskId": taskId]).text)
        XCTAssertEqual(deleted["status"] as? String, "deleted")
        let empty = try parseJSON(try callTool("task_list", [:]).text)
        XCTAssertEqual(empty["count"] as? Int, 0)
    }

    func testTaskCreateCronValidation() throws {
        let missing = try callTool("task_create", ["name": "x", "trigger": "cron"])
        XCTAssertTrue(missing.isError)
        XCTAssertTrue(missing.text.contains("cronExpression"))

        let invalid = try callTool("task_create", ["name": "x", "trigger": "cron", "cronExpression": "bad expr"])
        XCTAssertTrue(invalid.isError)
        XCTAssertTrue(invalid.text.contains("无效"))
    }

    func testUnknownTaskReturnsToolError() throws {
        let result = try callTool("task_get", ["taskId": UUID().uuidString])
        XCTAssertTrue(result.isError)
        XCTAssertTrue(result.text.contains("不存在"))
    }

    func testUnknownToolReturnsToolError() throws {
        let result = try callTool("no_such_tool", [:])
        XCTAssertTrue(result.isError)
        XCTAssertTrue(result.text.contains("未知工具"))
    }

    // MARK: - 执行工具

    func testQuickRunExecutesAndCreatesTask() throws {
        let result = try parseJSON(try callTool("quick_run", [
            "name": "临时脚本", "command": "echo quick-ok",
        ]).text)
        XCTAssertEqual(result["status"] as? String, "success")
        XCTAssertTrue((result["output"] as? String ?? "").contains("quick-ok"))
        XCTAssertEqual(result["exitCode"] as? Int, 0)

        let list = try parseJSON(try callTool("task_list", [:]).text)
        XCTAssertEqual(list["count"] as? Int, 1, "quick_run 应同时创建任务")
    }

    func testTaskRunAndPollExecution() throws {
        let created = try parseJSON(try callTool("task_create", [
            "name": "后台任务", "type": "shell", "command": "echo from-mcp", "trigger": "manual",
        ]).text)
        let taskId = try XCTUnwrap(created["taskId"] as? String)

        let run = try parseJSON(try callTool("task_run", ["taskId": taskId]).text)
        XCTAssertEqual(run["status"] as? String, "running")
        let executionId = try XCTUnwrap(run["executionId"] as? String)

        let finished = expectation(description: "execution finishes")
        func poll() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                do {
                    let got = try self.parseJSON(
                        try self.callTool("execution_get", ["executionId": executionId]).text)
                    let execution = try XCTUnwrap(got["execution"] as? [String: Any])
                    switch execution["status"] as? String {
                    case "success":
                        XCTAssertTrue((execution["output"] as? String ?? "").contains("from-mcp"))
                        XCTAssertEqual(execution["triggerSource"] as? String, "mcp")
                        finished.fulfill()
                    case "running", "pending":
                        poll()
                    default:
                        XCTFail("意外状态：\(execution["status"] ?? "")")
                    }
                } catch {
                    XCTFail("轮询失败：\(error)")
                }
            }
        }
        poll()
        wait(for: [finished], timeout: 10)
    }

    func testExecutionListFilterAndLimit() throws {
        let created = try parseJSON(try callTool("task_create", [
            "name": "列表任务", "type": "shell", "command": "echo 1", "trigger": "manual",
        ]).text)
        let taskId = try XCTUnwrap(created["taskId"] as? String)
        _ = try callTool("quick_run", ["name": "另一个", "command": "echo 2"])

        let byTask = try parseJSON(try callTool("execution_list", ["taskId": taskId]).text)
        XCTAssertEqual(byTask["count"] as? Int, 0, "该任务尚未执行")

        let all = try parseJSON(try callTool("execution_list", [:]).text)
        XCTAssertEqual(all["count"] as? Int, 1)
        let executions = try XCTUnwrap(all["executions"] as? [[String: Any]])
        XCTAssertEqual(executions[0]["triggerSource"] as? String, "mcp")
    }
}
