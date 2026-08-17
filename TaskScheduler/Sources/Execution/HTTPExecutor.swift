import Foundation

/// HTTP 执行引擎：URLSession 同步发起请求（调用方在后台线程调用），
/// 记录状态码与响应体；2xx 视为成功，非 2xx / 网络错误视为失败，超时单独标记。
enum HTTPExecutor {
    struct Result {
        let httpStatusCode: Int?
        let responseBody: String
        let errorOutput: String
        let succeeded: Bool
        let timedOut: Bool
    }

    static func run(
        url: String,
        method: String,
        headers: [String: String]?,
        body: String?,
        timeoutSeconds: Int,
        session: URLSession = .shared
    ) -> Result {
        guard !url.isEmpty, let requestURL = URL(string: url) else {
            return Result(
                httpStatusCode: nil, responseBody: "",
                errorOutput: "无效的 URL：\(url)", succeeded: false, timedOut: false)
        }

        var request = URLRequest(url: requestURL)
        request.httpMethod = method
        request.timeoutInterval = Double(max(1, timeoutSeconds))
        headers?.forEach { request.setValue($1, forHTTPHeaderField: $0) }
        if let body, !body.isEmpty {
            request.httpBody = Data(body.utf8)
        }

        let semaphore = DispatchSemaphore(value: 0)
        let box = ResultBox()
        session.dataTask(with: request) { data, response, error in
            defer { semaphore.signal() }
            box.set(Self.makeResult(data: data, response: response, error: error))
        }.resume()
        semaphore.wait()

        return box.result ?? Result(
            httpStatusCode: nil, responseBody: "",
            errorOutput: "请求未返回任何结果", succeeded: false, timedOut: false)
    }

    // MARK: - Internals

    private static func makeResult(data: Data?, response: URLResponse?, error: Error?) -> Result {
        if let error {
            return Result(
                httpStatusCode: nil,
                responseBody: "",
                errorOutput: "请求失败：\(error.localizedDescription)",
                succeeded: false,
                timedOut: (error as? URLError)?.code == .timedOut)
        }
        guard let http = response as? HTTPURLResponse else {
            return Result(
                httpStatusCode: nil, responseBody: "",
                errorOutput: "服务器未返回有效响应", succeeded: false, timedOut: false)
        }
        let ok = (200..<300).contains(http.statusCode)
        return Result(
            httpStatusCode: http.statusCode,
            responseBody: OutputCodec.decode(data ?? Data()),
            errorOutput: ok
                ? ""
                : "HTTP \(http.statusCode) \(HTTPURLResponse.localizedString(forStatusCode: http.statusCode))",
            succeeded: ok,
            timedOut: false)
    }
}

private final class ResultBox {
    let lock = NSLock()
    private var stored: HTTPExecutor.Result?

    var result: HTTPExecutor.Result? {
        lock.lock(); defer { lock.unlock() }
        return stored
    }

    func set(_ result: HTTPExecutor.Result) {
        lock.lock()
        stored = result
        lock.unlock()
    }
}
