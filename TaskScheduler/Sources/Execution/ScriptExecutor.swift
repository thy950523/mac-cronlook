import Foundation

/// 脚本执行引擎：通过 `/usr/bin/env <解释器> -c <命令>` 执行 Shell/Python 脚本，
/// 捕获 stdout/stderr/退出码；超时先 SIGTERM、宽限期后 SIGKILL。
enum ScriptExecutor {
    struct Result {
        let exitCode: Int32
        let output: String
        let errorOutput: String
        let timedOut: Bool
    }

    /// 写入执行记录的单字段最大字节数，超出截断（防止失控脚本撑爆内存/数据库）
    static let maxOutputBytes = 1024 * 1024

    /// 根据任务类型解析实际解释器：
    /// - Shell：使用表单选择值（bash/sh/zsh），缺省 bash
    /// - Python：表单值若为 python3/node 则尊重，否则一律 python3（表单默认 "bash" 不适用于 Python）
    static func resolveInterpreter(for task: TaskModel) -> String {
        switch task.type {
        case .shell:
            return task.scriptInterpreter ?? "bash"
        case .python:
            if let interpreter = task.scriptInterpreter,
               interpreter == "python3" || interpreter == "python" || interpreter == "node" {
                return interpreter
            }
            return "python3"
        case .http:
            return task.scriptInterpreter ?? "bash"
        }
    }

    /// 同步执行，会阻塞当前线程直到进程退出或超时；请在后台线程调用。
    static func run(command: String, interpreter: String, timeoutSeconds: Int) -> Result {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [interpreter, "-c", command]
        process.environment = ProcessInfo.processInfo.environment
        process.qualityOfService = .userInitiated

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        do {
            try process.run()
        } catch {
            return Result(
                exitCode: 127,
                output: "",
                errorOutput: "无法启动 \(interpreter)：\(error.localizedDescription)",
                timedOut: false
            )
        }

        let state = RunState()
        startWatchdog(process: process, timeoutSeconds: timeoutSeconds, state: state)

        // 输出可能超过管道缓冲区（64KB），必须在等待退出期间并发读取，否则子进程会写阻塞
        let ioQueue = DispatchQueue(label: "com.taskscheduler.executor.io", attributes: .concurrent)
        let ioGroup = DispatchGroup()
        var stdoutData = Data()
        var stderrData = Data()

        ioGroup.enter()
        ioQueue.async {
            let data = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
            state.lock.lock(); stdoutData = data; state.lock.unlock()
            ioGroup.leave()
        }
        ioGroup.enter()
        ioQueue.async {
            let data = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            state.lock.lock(); stderrData = data; state.lock.unlock()
            ioGroup.leave()
        }

        process.waitUntilExit()
        state.lock.lock()
        let timedOut = state.timedOut
        state.lock.unlock()
        ioGroup.wait()

        return Result(
            exitCode: process.terminationReason == .uncaughtSignal ? -1 : process.terminationStatus,
            output: Self.decode(stdoutData),
            errorOutput: Self.decode(stderrData) + (timedOut ? "\n[执行超时（\(timeoutSeconds) 秒），进程已强制终止]" : ""),
            timedOut: timedOut
        )
    }

    // MARK: - Internals

    /// watchdog 状态与数据读取共享的锁保护
    private final class RunState {
        let lock = NSLock()
        var timedOut = false
    }

    private static func startWatchdog(process: Process, timeoutSeconds: Int, state: RunState) {
        DispatchQueue.global().asyncAfter(deadline: .now() + Double(max(1, timeoutSeconds))) {
            state.lock.lock()
            let stillRunning = process.isRunning && !state.timedOut
            if stillRunning { state.timedOut = true }
            state.lock.unlock()
            guard stillRunning else { return }

            process.terminate()
            // SIGTERM 宽限期后仍未退出则 SIGKILL
            DispatchQueue.global().asyncAfter(deadline: .now() + 3) {
                if process.isRunning {
                    kill(process.processIdentifier, SIGKILL)
                }
            }
        }
    }

    private static func decode(_ data: Data) -> String {
        var text = String(decoding: data, as: UTF8.self)
        if data.count > maxOutputBytes {
            let truncated = data.prefix(maxOutputBytes)
            text = String(decoding: truncated, as: UTF8.self)
                + "\n...[输出超过 \(maxOutputBytes) 字节，已截断]"
        }
        return text
    }
}
