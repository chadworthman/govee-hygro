import XCTest
@testable import GoveeKit

final class RowTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 2_000_000)
    let office = Sensor(sku: "H5179", device: "3", name: "Wifi Thermo - Office")
    let guitar = Sensor(sku: "H5179", device: "1", name: "Wifi Thermo - 214e")

    func config(_ unit: TempUnit = .C, _ sensors: [String: SensorSettings] = [:]) -> Config {
        Config(apiKey: "k", unit: unit, sensors: sensors)
    }
    func reading(_ s: Sensor, _ t: Double = 21.43, h: Double = 43.2, ago: TimeInterval = 0) -> Reading {
        Reading(sensor: s, tempC: t, humidity: h, fetchedAt: now.addingTimeInterval(-ago))
    }
    func row(_ r: Reading, _ c: Config) -> Row { rows(from: Snapshot(readings: [r], error: false), config: c, now: now)[0] }

    func test_row_formatsCelsius() {
        let r = row(reading(office), config())
        XCTAssertEqual(r.temp, "21.4°"); XCTAssertEqual(r.humidity, "43%")
    }
    func test_row_formatsFahrenheit() {
        XCTAssertEqual(row(reading(office), config(.F)).temp, "70.6°")
    }
    func test_row_age() {
        XCTAssertEqual(row(reading(office, ago: 30), config()).age, "now")
        XCTAssertEqual(row(reading(office, ago: 4 * 60), config()).age, "4m")
        XCTAssertEqual(row(reading(office, ago: 75 * 60), config()).age, "1h")
    }
    func test_row_alertWhenAboveHumMax() {
        let c = config(.C, ["Wifi Thermo - Office": SensorSettings(humMax: 60)])
        XCTAssertTrue(row(reading(office, h: 61), c).alert)
        XCTAssertFalse(row(reading(office, h: 59), c).alert)
    }
    func test_row_alertWhenBelowTempMin() {
        let c = config(.C, ["Wifi Thermo - Office": SensorSettings(tempMin: 16)])
        XCTAssertTrue(row(reading(office, 15.9), c).alert)
    }
    func test_row_noLimitsForName_noAlert() {
        let c = config(.C, ["Wifi Thermo - Typo": SensorSettings(humMax: 10)])
        XCTAssertFalse(row(reading(office, h: 99), c).alert)
    }
    func test_row_staleAfter30min() {
        XCTAssertTrue(row(reading(office, ago: 31 * 60), config()).stale)
        XCTAssertFalse(row(reading(office, ago: 29 * 60), config()).stale)
    }
    func test_row_trimsPrefixAndUsesIcon() {
        let c = config(.C, ["Wifi Thermo - 214e": SensorSettings(icon: "🎸")])
        let r = row(reading(guitar), c)
        XCTAssertEqual(r.name, "214e"); XCTAssertEqual(r.icon, "🎸")
        XCTAssertNil(row(reading(office), c).icon)
    }
    func test_rows_sortedByName() {
        let s = Snapshot(readings: [reading(office), reading(guitar)], error: false)
        XCTAssertEqual(rows(from: s, config: config(), now: now).map(\.name), ["214e", "Office"])
    }
    func test_config_decodesExampleShape() throws {
        let json = #"{"apiKey":"k","unit":"F","sensors":{"Wifi Thermo - 214e":{"icon":"🎸","humMin":45,"humMax":55}}}"#
        let c = try JSONDecoder().decode(Config.self, from: Data(json.utf8))
        XCTAssertEqual(c.unit, .F)
        XCTAssertEqual(c.sensors["Wifi Thermo - 214e"]?.humMin, 45)
        XCTAssertNil(c.sensors["Wifi Thermo - 214e"]?.tempMax)
    }

    func test_row_fahrenheitLimitsAreInFahrenheit() {
        let c = config(.F, ["Wifi Thermo - Office": SensorSettings(tempMin: 60, tempMax: 80)])
        XCTAssertFalse(row(reading(office, 21.4), c).alert)   // 70.5°F, inside 60–80
        XCTAssertTrue(row(reading(office, 27.0), c).alert)    // 80.6°F
    }

    func test_timelineDates_every5MinFor1h() {
        let d = timelineDates(from: now)
        XCTAssertEqual(d.count, 13)
        XCTAssertEqual(d.first, now)
        XCTAssertEqual(d.last, now.addingTimeInterval(3600))
        XCTAssertEqual(d[1].timeIntervalSince(d[0]), 300)
    }

    func test_row_carriesBarData() {
        let c = config(.C, ["Wifi Thermo - 214e": SensorSettings(icon: "🎸", image: "214e", humMin: 45, humMax: 55)])
        let r = row(reading(guitar, h: 55.4), c)
        XCTAssertEqual(r.image, "214e")
        XCTAssertEqual(r.humidityValue, 55.4, accuracy: 0.001)
        XCTAssertEqual(r.humMin, 45); XCTAssertEqual(r.humMax, 55)
    }

    func test_barFraction_clampsToScale() {
        XCTAssertEqual(barFraction(25), 0, accuracy: 0.001)
        XCTAssertEqual(barFraction(50), 0.5, accuracy: 0.001)
        XCTAssertEqual(barFraction(75), 1, accuracy: 0.001)
        XCTAssertEqual(barFraction(10), 0, accuracy: 0.001)
        XCTAssertEqual(barFraction(95), 1, accuracy: 0.001)
    }

    func test_row_idIsDevice() {
        XCTAssertEqual(row(reading(guitar), config()).id, "1")
    }

    func test_row_warnBetweenWarnAndAlertLimits() {
        let c = config(.C, ["Wifi Thermo - 214e": SensorSettings(humMin: 40, humMax: 60, humWarnMin: 45, humWarnMax: 55)])
        func r(_ h: Double) -> Row { row(reading(guitar, h: h), c) }
        XCTAssertFalse(r(50).warn); XCTAssertFalse(r(50).alert)
        XCTAssertTrue(r(56).warn);  XCTAssertFalse(r(56).alert)
        XCTAssertTrue(r(42).warn);  XCTAssertFalse(r(42).alert)
        XCTAssertFalse(r(61).warn); XCTAssertTrue(r(61).alert)
        XCTAssertEqual(r(50).humWarnMin, 45); XCTAssertEqual(r(50).humWarnMax, 55)
    }

    func test_row_carriesTilt() {
        let c = config(.C, ["Wifi Thermo - 214e": SensorSettings(image: "214e", tilt: 45)])
        XCTAssertEqual(row(reading(guitar), c).tilt, 45)
        XCTAssertEqual(row(reading(office), c).tilt, 0)
    }

    func test_row_offlineFlag() {
        let snap = Snapshot(readings: [reading(office), reading(guitar)], error: true, offline: ["1"])
        let rs = rows(from: snap, config: config(), now: now)
        XCTAssertTrue(rs.first { $0.id == "1" }!.offline)
        XCTAssertFalse(rs.first { $0.id == "3" }!.offline)
    }
}
