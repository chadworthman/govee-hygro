import Foundation

public enum TempUnit: String, Codable, Sendable { case C, F }

/// Per-sensor display and alert settings, keyed by the device name in the Govee app.
public struct SensorSettings: Codable, Equatable, Sendable {
    public var icon: String?
    /// Name of a PNG in the widget bundle (without extension); shown instead of `icon` when present.
    public var image: String?
    /// Degrees to rotate the image (guitars at 45° look like they're being played).
    public var tilt: Double?
    public var tempMin, tempMax, humMin, humMax: Double?
    /// Inner humidity range: outside it (but inside humMin/humMax) is a yellow warning.
    public var humWarnMin, humWarnMax: Double?
    public init(icon: String? = nil, image: String? = nil, tilt: Double? = nil, tempMin: Double? = nil, tempMax: Double? = nil,
                humMin: Double? = nil, humMax: Double? = nil, humWarnMin: Double? = nil, humWarnMax: Double? = nil) {
        self.humWarnMin = humWarnMin; self.humWarnMax = humWarnMax
        self.icon = icon; self.image = image; self.tilt = tilt; self.tempMin = tempMin; self.tempMax = tempMax; self.humMin = humMin; self.humMax = humMax
    }
}

public struct Config: Codable, Sendable {
    public let apiKey: String
    public let unit: TempUnit
    public let sensors: [String: SensorSettings]
    public init(apiKey: String, unit: TempUnit, sensors: [String: SensorSettings]) {
        self.apiKey = apiKey; self.unit = unit; self.sensors = sensors
    }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        apiKey = try c.decode(String.self, forKey: .apiKey)
        unit = try c.decodeIfPresent(TempUnit.self, forKey: .unit) ?? .C
        sensors = try c.decodeIfPresent([String: SensorSettings].self, forKey: .sensors) ?? [:]
    }
}
