import Foundation

public struct Sensor: Codable, Hashable, Sendable {
    public let sku: String
    public let device: String
    public let name: String
    public init(sku: String, device: String, name: String) {
        self.sku = sku; self.device = device; self.name = name
    }
}

public struct Reading: Codable, Equatable, Sendable {
    public let sensor: Sensor
    public let tempC: Double
    public let humidity: Double
    public let fetchedAt: Date
    public init(sensor: Sensor, tempC: Double, humidity: Double, fetchedAt: Date) {
        self.sensor = sensor; self.tempC = tempC; self.humidity = humidity; self.fetchedAt = fetchedAt
    }
}
