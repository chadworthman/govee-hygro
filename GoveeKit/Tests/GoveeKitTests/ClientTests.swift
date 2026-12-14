import XCTest
@testable import GoveeKit

/// Serves fixtures by path + device; devices in `failing` get HTTP 500, `down` throws for everything.
final class StubTransport: Transport, @unchecked Sendable {
    var failing: Set<String> = []
    var down = false
    var status = 200
    var devicesBody: Data?
    var offline: Set<String> = []
    func send(_ req: URLRequest) async throws -> (Data, HTTPURLResponse) {
        if down { throw URLError(.notConnectedToInternet) }
        let url = req.url!
        func resp(_ code: Int) -> HTTPURLResponse { HTTPURLResponse(url: url, statusCode: code, httpVersion: nil, headerFields: nil)! }
        if status != 200 { return (Data(), resp(status)) }
        if url.path.hasSuffix("/user/devices") { return (devicesBody ?? fixture("devices"), resp(200)) }
        let body = try JSONSerialization.jsonObject(with: req.httpBody!) as! [String: Any]
        let device = (body["payload"] as! [String: Any])["device"] as! String
        if failing.contains(device) { return (Data(), resp(500)) }
        if offline.contains(device) {
            let body = #"{"code":200,"payload":{"capabilities":[{"type":"devices.capabilities.online","instance":"online","state":{"value":false}},{"type":"devices.capabilities.property","instance":"sensorTemperature","state":{"value":70}},{"type":"devices.capabilities.property","instance":"sensorHumidity","state":{"value":50}}]}}"#
            return (Data(body.utf8), resp(200))
        }
        return (fixture("state-" + device.suffix(2)), resp(200))
    }
}

final class ClientTests: XCTestCase {
    var cache: ReadingCache!
    let t0 = Date(timeIntervalSince1970: 1_000_000)

    override func setUp() {
        let suite = "test-\(UUID())"
        cache = ReadingCache(defaults: UserDefaults(suiteName: suite)!)
    }

    func client(_ t: StubTransport, at: Date) -> GoveeClient {
        GoveeClient(apiKey: "k", transport: t, cache: cache, now: { at })
    }

    func test_snapshot_allOK() async {
        let s = await client(StubTransport(), at: t0).snapshot()
        XCTAssertEqual(s.readings.count, 3)
        XCTAssertFalse(s.error)
        XCTAssertTrue(s.readings.allSatisfy { $0.fetchedAt == t0 })
    }

    func test_snapshot_sendsApiKeyHeader() async throws {
        final class Spy: Transport, @unchecked Sendable {
            let lock = NSLock()
            var keys: [String?] = []
            let inner = StubTransport()
            func send(_ r: URLRequest) async throws -> (Data, HTTPURLResponse) {
                lock.withLock { keys.append(r.value(forHTTPHeaderField: "Govee-API-Key")) }
                return try await inner.send(r)
            }
        }
        let spy = Spy()
        let t0 = self.t0; _ = await GoveeClient(apiKey: "k", transport: spy, cache: cache, now: { t0 }).snapshot()
        XCTAssertFalse(spy.keys.isEmpty)
        XCTAssertTrue(spy.keys.allSatisfy { $0 == "k" })
    }

    func test_snapshot_oneSensorFails_usesCachedForThatOne() async {
        _ = await client(StubTransport(), at: t0).snapshot()
        let t = StubTransport(); t.failing = ["AA:AA:AA:AA:AA:AA:00:02"]
        let t1 = t0.addingTimeInterval(900)
        let s = await client(t, at: t1).snapshot()
        XCTAssertEqual(s.readings.count, 3)
        XCTAssertTrue(s.error)
        XCTAssertEqual(s.readings.first { $0.sensor.device.hasSuffix("02") }?.fetchedAt, t0)
        XCTAssertEqual(s.readings.filter { $0.fetchedAt == t1 }.count, 2)
    }

    func test_snapshot_networkDown_returnsAllCached() async {
        _ = await client(StubTransport(), at: t0).snapshot()
        let t = StubTransport(); t.down = true
        let s = await client(t, at: t0.addingTimeInterval(900)).snapshot()
        XCTAssertEqual(s.readings.count, 3)
        XCTAssertTrue(s.error)
        XCTAssertTrue(s.readings.allSatisfy { $0.fetchedAt == t0 })
    }

    func test_snapshot_401_noCache_returnsEmptyWithError() async {
        let t = StubTransport(); t.status = 401
        let s = await client(t, at: t0).snapshot()
        XCTAssertEqual(s.readings, [])
        XCTAssertTrue(s.error)
    }

    func test_snapshot_emptyDeviceList_keepsCachedSensorsWithError() async {
        _ = await client(StubTransport(), at: t0).snapshot()
        let t = StubTransport(); t.devicesBody = Data(#"{"code":200,"message":"success","data":[]}"#.utf8)
        let s = await client(t, at: t0.addingTimeInterval(900)).snapshot()
        XCTAssertEqual(s.readings.count, 3)
        XCTAssertTrue(s.error)
    }

    func test_snapshot_bodyCodeNot200_isError() async {
        _ = await client(StubTransport(), at: t0).snapshot()
        let t = StubTransport(); t.devicesBody = Data(#"{"code":429,"message":"rate limited","data":[]}"#.utf8)
        let s = await client(t, at: t0.addingTimeInterval(900)).snapshot()
        XCTAssertEqual(s.readings.count, 3)
        XCTAssertTrue(s.error)
    }

    func test_snapshot_reportsOfflineSensors() async {
        _ = await client(StubTransport(), at: t0).snapshot()
        let t = StubTransport(); t.offline = ["AA:AA:AA:AA:AA:AA:00:02"]
        let s = await client(t, at: t0.addingTimeInterval(900)).snapshot()
        XCTAssertEqual(s.offline, ["AA:AA:AA:AA:AA:AA:00:02"])
        XCTAssertEqual(s.readings.count, 3)
        XCTAssertEqual(s.readings.first { $0.sensor.device.hasSuffix("02") }?.fetchedAt, t0)
    }

    func test_snapshot_allOnline_noOffline() async {
        let s = await client(StubTransport(), at: t0).snapshot()
        XCTAssertEqual(s.offline, [])
    }
}
