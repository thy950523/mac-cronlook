import XCTest
@testable import TaskScheduler

/// URLProtocol 打桩：拦截请求返回预设响应，测试不依赖真实网络
final class MockURLProtocol: URLProtocol {
    /// 返回 (状态码, 响应体)；抛错则模拟网络失败
    static var handler: ((URLRequest) throws -> (Int, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = MockURLProtocol.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        do {
            let (status, data) = try handler(request)
            let response = HTTPURLResponse(
                url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private extension URLRequest {
    /// URLProtocol 收到的请求 body 已转为流，需要从流读回
    var bodyData: Data? {
        if let httpBody { return httpBody }
        guard let stream = httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let bufferSize = 4096
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
        defer { buffer.deallocate() }
        while stream.hasBytesAvailable {
            let read = stream.read(buffer, maxLength: bufferSize)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return data
    }
}

final class HTTPExecutorTests: XCTestCase {
    private var session: URLSession!

    override func setUpWithError() throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        session = URLSession(configuration: config)
    }

    override func tearDown() {
        MockURLProtocol.handler = nil
    }

    /// 命名为 execute，避免与 XCTestCase.run() 撞名
    private func execute(
        url: String = "https://api.example.com/data",
        method: String = "GET",
        headers: [String: String]? = nil,
        body: String? = nil,
        timeout: Int = 10
    ) -> HTTPExecutor.Result {
        HTTPExecutor.run(
            url: url, method: method, headers: headers, body: body,
            timeoutSeconds: timeout, session: session)
    }

    func testGETSuccess() {
        MockURLProtocol.handler = { _ in (200, Data("{\"ok\":true}".utf8)) }

        let result = execute()
        XCTAssertTrue(result.succeeded)
        XCTAssertFalse(result.timedOut)
        XCTAssertEqual(result.httpStatusCode, 200)
        XCTAssertEqual(result.responseBody, "{\"ok\":true}")
        XCTAssertTrue(result.errorOutput.isEmpty)
    }

    func testPOSTSendsMethodHeadersAndBody() {
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Test"), "abc")
            XCTAssertEqual(request.bodyData, Data("{\"page\":1}".utf8))
            return (201, Data("created".utf8))
        }

        let result = execute(method: "POST", headers: ["X-Test": "abc"], body: "{\"page\":1}")
        XCTAssertTrue(result.succeeded)
        XCTAssertEqual(result.httpStatusCode, 201)
        XCTAssertEqual(result.responseBody, "created")
    }

    func testNon2xxIsFailureWithBodyRecorded() {
        MockURLProtocol.handler = { _ in (404, Data("not found".utf8)) }

        let result = execute()
        XCTAssertFalse(result.succeeded)
        XCTAssertEqual(result.httpStatusCode, 404)
        XCTAssertTrue(result.errorOutput.contains("404"))
        // 失败时的响应体仍然记录，便于排查
        XCTAssertEqual(result.responseBody, "not found")
    }

    func testNetworkErrorIsFailure() {
        MockURLProtocol.handler = { _ in throw URLError(.notConnectedToInternet) }

        let result = execute()
        XCTAssertFalse(result.succeeded)
        XCTAssertNil(result.httpStatusCode)
        XCTAssertFalse(result.errorOutput.isEmpty)
        XCTAssertFalse(result.timedOut)
    }

    func testTimeoutIsMarkedSeparately() {
        MockURLProtocol.handler = { _ in throw URLError(.timedOut) }

        let result = execute()
        XCTAssertFalse(result.succeeded)
        XCTAssertTrue(result.timedOut)
    }

    func testEmptyURLFailsImmediately() {
        let result = execute(url: "")
        XCTAssertFalse(result.succeeded)
        XCTAssertTrue(result.errorOutput.contains("无效"))
    }
}
