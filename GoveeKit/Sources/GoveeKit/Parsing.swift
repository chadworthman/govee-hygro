import Foundation

public enum GoveeError: Error, Equatable {
    case badResponse
    case missing(String)
    case http(Int)
    case offline
    case noDevices
}

private struct DevicesResponse: Decodable {
    struct Device: Decodable { let sku: String; let device: String; let deviceName: String; let type: String }
    let code: Int?
    let data: [Device]?
}

private struct StateResponse: Decodable {
    struct Cap: Decodable {
        struct State: Decodable { let value: JSONValue? }
        let instance: String
        let state: State?
    }
    struct Payload: Decodable { let capabilities: [Cap] }
    let payload: Payload
}

/// Capability values can be bool, number or string.
private enum JSONValue: Decodable {
    case number(Double), bool(Bool), other
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let d = try? c.decode(Double.self) { self = .number(d) }
        else { self = .other }
    }
    var number: Double? { if case .number(let d) = self { d } else { nil } }
}

/// Thermometers only; other device types on the account are ignored.
public func parseSensors(_ data: Data) throws -> [Sensor] {
    let r = try JSONDecoder().decode(DevicesResponse.self, from: data)
    guard r.code == nil || r.code == 200 else { throw GoveeError.http(r.code!) }
    let sensors = (r.data ?? [])
        .filter { $0.type == "devices.types.thermometer" }
        .map { Sensor(sku: $0.sku, device: $0.device, name: $0.deviceName) }
    guard !sensors.isEmpty else { throw GoveeError.noDevices }
    return sensors
}

/// Govee reports sensorTemperature in °F; normalised here to °C.
public func parseReading(_ data: Data, sensor: Sensor, at: Date) throws -> Reading {
    let caps = try JSONDecoder().decode(StateResponse.self, from: data).payload.capabilities
    // An offline sensor may still report its last value; treat it as a failed read so the cached age shows.
    if case .bool(false) = caps.first(where: { $0.instance == "online" })?.state?.value { throw GoveeError.offline }
    func value(_ name: String) throws -> Double {
        guard let v = caps.first(where: { $0.instance == name })?.state?.value?.number else {
            throw GoveeError.missing(name)
        }
        return v
    }
    let f = try value("sensorTemperature")
    return Reading(sensor: sensor, tempC: (f - 32) * 5 / 9, humidity: try value("sensorHumidity"), fetchedAt: at)
}
