import XCTest
@testable import GoveeKit

final class HistoryTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 5_000_000)
    let s = Sensor(sku: "H5179", device: "d1", name: "x")
    func cache() -> ReadingCache { ReadingCache(defaults: UserDefaults(suiteName: "h-\(UUID())")!) }
    func r(_ ago: TimeInterval, _ h: Double) -> Reading { Reading(sensor: s, tempC: 20, humidity: h, fetchedAt: t0.addingTimeInterval(-ago)) }

    func test_record_appendsAndReadsBackInOrder() {
        let c = cache()
        c.record([r(1800, 50)], now: t0); c.record([r(900, 51)], now: t0); c.record([r(0, 52)], now: t0)
        XCTAssertEqual(c.history["d1"]?.map(\.humidity), [50, 51, 52])
    }

    func test_record_skipsDuplicateTimestamps() {
        let c = cache()
        c.record([r(0, 50)], now: t0); c.record([r(0, 50)], now: t0)
        XCTAssertEqual(c.history["d1"]?.count, 1)
    }

    func test_record_prunesOlderThan7Days() {
        let c = cache()
        c.record([r(8 * 86400, 40)], now: t0)
        c.record([r(0, 50)], now: t0)
        XCTAssertEqual(c.history["d1"]?.map(\.humidity), [50])
    }

    func test_snapshot_recordsOnlyFreshReadings() async {
        let c = cache()
        let ok = StubTransport()
        _ = await GoveeClient(apiKey: "k", transport: ok, cache: c, now: { [t0] in t0 }).snapshot()
        let down = StubTransport(); down.down = true
        let later = t0.addingTimeInterval(900)
        let snap = await GoveeClient(apiKey: "k", transport: down, cache: c, now: { later }).snapshot()
        XCTAssertEqual(c.history.count, 3)
        XCTAssertTrue(c.history.values.allSatisfy { $0.count == 1 })
        XCTAssertEqual(snap.history.count, 3)
    }
}
