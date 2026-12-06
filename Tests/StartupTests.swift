import XCTest
@testable import Circuit_Breaker

private final class StubServer: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let scenario = request.value(forHTTPHeaderField: "Test-Scenario") ?? "valid"
        if scenario == "timeout" {
            client?.urlProtocol(self, didFailWithError: URLError(.timedOut))
            return
        }
        let response = HTTPURLResponse(url: request.url!, statusCode: scenario == "error" ? 503 : 200,
                                       httpVersion: nil, headerFields: nil)!
        let bodies = ["empty": "", "blankToken": " #https://example.org", "invalidURL": "abc#http://example.org",
                      "noHost": "abc#https:///path", "noSeparator": "https://example.org"]
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data((bodies[scenario] ?? "abc#https://example.org/page#section").utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private actor CountingClient: EntryFetching {
    let client: EntryClient
    private(set) var count = 0

    init(scenario: String) {
        let configuration = RequestPolicy.configuration()
        configuration.protocolClasses = [StubServer.self]
        configuration.httpAdditionalHeaders = ["Test-Scenario": scenario]
        client = EntryClient(session: URLSession(configuration: configuration))
    }

    func fetch(_ parameters: EntryParameters) async throws -> SavedEntry? {
        count += 1
        return try await client.fetch(parameters)
    }
}

@MainActor
final class StartupTests: XCTestCase {
    let parameters = EntryParameters(systemVersion: "18.6", language: "en", deviceModel: "iphone", country: "AE")

    func testRequestContractAndPrivacyAddress() throws {
        let request = EntryClient.request(for: parameters)
        let components = try XCTUnwrap(URLComponents(url: XCTUnwrap(request.url), resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.host, "gtappinfo.top")
        XCTAssertEqual(components.path, "/ios-vdm-35/server.php")
        XCTAssertEqual(components.scheme, "https")
        XCTAssertEqual(components.queryItems?.map(\.name), ["token"])
        let token = try XCTUnwrap(components.queryItems?.first?.value)
        XCTAssertEqual(String(data: try XCTUnwrap(Data(base64Encoded: token)), encoding: .utf8),
                       "p=Bs2675kDjkb5Ga&os=18.6&lng=en&devicemodel=iphone&country=AE")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.timeoutInterval, 15)
        XCTAssertEqual(request.cachePolicy, .reloadIgnoringLocalAndRemoteCacheData)
        XCTAssertEqual(BrowserPage.privacyAddress, "https://gtappinfo.top/a-vdm-30/privacy-policy/")
    }

    func testCorruptRecordThenSuccessfulFirstLaunchAndOfflineRelaunch() async {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data([0]), forKey: "savedEntry")
        let store = EntryStore(storage: defaults)
        let client = CountingClient(scenario: "valid")
        let model = StartupViewModel(store: store, client: client, parameters: parameters)
        XCTAssertEqual(model.route, .loading)
        await model.start()
        await model.start()
        let calls = await client.count
        XCTAssertEqual(calls, 1)
        let entry = SavedEntry(token: "abc", address: "https://example.org/page#section")
        XCTAssertEqual(store.load(), entry)
        XCTAssertEqual(model.route, .content(entry.address))
        model.openGame()
        XCTAssertEqual(model.route, .game)
        let offline = CountingClient(scenario: "timeout")
        let next = StartupViewModel(store: EntryStore(storage: defaults), client: offline, parameters: parameters)
        XCTAssertEqual(next.route, .content(entry.address))
        await next.start()
        let relaunchCalls = await offline.count
        XCTAssertEqual(relaunchCalls, 0)
    }

    func testInvalidResponsesAndTransportFailuresOpenGame() async {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = EntryStore(storage: defaults)
        for scenario in ["empty", "blankToken", "invalidURL", "noHost", "noSeparator", "error", "timeout"] {
            let model = StartupViewModel(store: store, client: CountingClient(scenario: scenario), parameters: parameters)
            await model.start()
            XCTAssertEqual(model.route, .game, scenario)
            XCTAssertNil(store.load())
        }
    }
}
