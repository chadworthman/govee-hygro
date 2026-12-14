import XCTest
@testable import GoveeKit

final class CSVTests: XCTestCase {
    let csv = "\u{FEFF}Timestamp for sample frequency every 1 min min, Temperature_Celsius(calibrated -0.6 deg C),Relative_Humidity\n" +
        (0..<60).map { String(format: "2026-12-14 10:%02d:00,20.7,%.1f", $0, 50 + Double($0) / 10) }.joined(separator: "\n") + "\n"
    var utc: TimeZone { TimeZone(identifier: "UTC")! }

    func test_parseGoveeCSV_readsRowsInLocalTime() throws {
        let pts = try parseGoveeCSV(Data(csv.utf8), timeZone: utc, every: 60)
        XCTAssertEqual(pts.count, 60)
        XCTAssertEqual(pts[0].date, ISO8601DateFormatter().date(from: "2026-12-14T10:00:00Z"))
        XCTAssertEqual(pts[0].tempC, 20.7); XCTAssertEqual(pts[5].humidity, 50.5, accuracy: 0.001)
    }

    func test_parseGoveeCSV_downsamplesTo15min() throws {
        let pts = try parseGoveeCSV(Data(csv.utf8), timeZone: utc, every: 900)
        XCTAssertEqual(pts.map(\.humidity), [50.0, 51.5, 53.0, 54.5])
    }

    func test_parseGoveeCSV_rejectsWrongHeader() {
        XCTAssertThrowsError(try parseGoveeCSV(Data("a,b\n1,2\n".utf8), timeZone: utc, every: 900))
    }

    func test_importHistory_mergesOncePrunesTo7Days() throws {
        let c = ReadingCache(defaults: UserDefaults(suiteName: "csv-\(UUID())")!)
        let now = ISO8601DateFormatter().date(from: "2026-12-14T11:00:00Z")!
        let old = HistoryPoint(date: now.addingTimeInterval(-8 * 86400), humidity: 40, tempC: 20)
        let recent = HistoryPoint(date: now.addingTimeInterval(-3600), humidity: 50, tempC: 20)
        XCTAssertTrue(c.importHistory([old, recent], device: "d1", key: "f.csv", now: now))
        XCTAssertFalse(c.importHistory([recent], device: "d1", key: "f.csv", now: now))
        XCTAssertEqual(c.history["d1"], [recent])
    }
}
