import XCTest
@testable import TaskScheduler

final class ScriptExecutorTests: XCTestCase {
    func testSuccessWithOutput() {
        let result = ScriptExecutor.run(command: "echo hello", interpreter: "bash", timeoutSeconds: 10)
        XCTAssertFalse(result.timedOut)
        XCTAssertEqual(result.exitCode, 0)
        XCTAssertEqual(result.output.trimmingCharacters(in: .whitespacesAndNewlines), "hello")
        XCTAssertTrue(result.errorOutput.isEmpty)
    }

    func testNonZeroExitAndStderrCapture() {
        let result = ScriptExecutor.run(command: "echo oops 1>&2; exit 3", interpreter: "bash", timeoutSeconds: 10)
        XCTAssertEqual(result.exitCode, 3)
        XCTAssertTrue(result.errorOutput.contains("oops"))
    }

    func testTimeoutKillsProcessQuickly() {
        let start = Date()
        let result = ScriptExecutor.run(command: "sleep 30", interpreter: "bash", timeoutSeconds: 1)
        XCTAssertTrue(result.timedOut)
        XCTAssertNotEqual(result.exitCode, 0)
        XCTAssertTrue(result.errorOutput.contains("执行超时"))
        // 被及时终止，而不是等满 30 秒
        XCTAssertLessThan(Date().timeIntervalSince(start), 10)
    }

    func testPythonInterpreter() {
        let result = ScriptExecutor.run(command: "print('py-ok')", interpreter: "python3", timeoutSeconds: 10)
        XCTAssertEqual(result.exitCode, 0)
        XCTAssertEqual(result.output.trimmingCharacters(in: .whitespacesAndNewlines), "py-ok")
    }

    func testMissingInterpreterReportsError() {
        let result = ScriptExecutor.run(
            command: "echo hi", interpreter: "definitely-not-an-interpreter", timeoutSeconds: 5)
        XCTAssertNotEqual(result.exitCode, 0)
        XCTAssertTrue(result.errorOutput.contains("definitely-not-an-interpreter"))
    }

    func testLargeOutputDoesNotDeadlock() {
        // 超过管道缓冲区（64KB）的输出必须能并发读完，否则子进程会写阻塞导致假死
        let result = ScriptExecutor.run(
            command: "printf 'x%.0s' {1..200000}", interpreter: "bash", timeoutSeconds: 15)
        XCTAssertEqual(result.exitCode, 0)
        XCTAssertEqual(result.output.count, 200_000)
    }

    func testResolveInterpreter() {
        var shell = TaskModel(name: "s", type: .shell, command: "echo", trigger: .manual)
        shell.scriptInterpreter = "zsh"
        XCTAssertEqual(ScriptExecutor.resolveInterpreter(for: shell), "zsh")
        shell.scriptInterpreter = nil
        XCTAssertEqual(ScriptExecutor.resolveInterpreter(for: shell), "bash")

        var python = TaskModel(name: "p", type: .python, command: "pass", trigger: .manual)
        python.scriptInterpreter = "bash" // 表单历史遗留值
        XCTAssertEqual(ScriptExecutor.resolveInterpreter(for: python), "python3")
        python.scriptInterpreter = "node"
        XCTAssertEqual(ScriptExecutor.resolveInterpreter(for: python), "node")
    }
}
