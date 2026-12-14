import XCTest
@testable import GoveeKit

// Govee returns sensorTemperature in °F regardless of app setting.
// Recorded 2026-12-14: Office 71.6°F, app showed 22.0°C (confirmed by Chad).
final class ParsingTests: XCTestCase {
    func test_parseSensors_returnsOnlyThermometers() throws {
        let sensors = try parseSensors(fixture("devices"))
        XCTAssertEqual(sensors.count, 3)
        XCTAssertEqual(Set(sensors.map(\.name)),
                       ["Wifi Thermo - 214e", "Wifi Thermo - 326ce", "Wifi Thermo - Office"])
        XCTAssertEqual(sensors.first { $0.name == "Wifi Thermo - Office" }?.device, "AA:AA:AA:AA:AA:AA:00:03")
        XCTAssertEqual(sensors.first?.sku, "H5179")
    }

    func test_parseReading_normalisesToCelsius() throws {
        let office = Sensor(sku: "H5179", device: "AA:AA:AA:AA:AA:AA:00:03", name: "Wifi Thermo - Office")
        let at = Date(timeIntervalSince1970: 1_000)
        let r = try parseReading(fixture("state-03"), sensor: office, at: at)
        XCTAssertEqual(r.tempC, 22.0, accuracy: 0.1)
        XCTAssertEqual(r.humidity, 52.9, accuracy: 0.001)
        XCTAssertEqual(r.fetchedAt, at)
        XCTAssertEqual(r.sensor, office)
    }

    func test_parseReading_missingCapability_throws() {
        let s = Sensor(sku: "H5179", device: "x", name: "x")
        let body = #"{"code":200,"payload":{"capabilities":[{"type":"devices.capabilities.online","instance":"online","state":{"value":false}}]}}"#
        XCTAssertThrowsError(try parseReading(Data(body.utf8), sensor: s, at: .now))
    }
}
