import Foundation

/// Last good reading per device and the last device list, as JSON in UserDefaults.
public final class ReadingCache: @unchecked Sendable {
    private let defaults: UserDefaults
    private let readingsKey = "readings", sensorsKey = "sensors", historyKey = "history"

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public var readings: [String: Reading] {
        get { load(readingsKey) ?? [:] }
        set { save(newValue, readingsKey) }
    }

    public var sensors: [Sensor] {
        get { load(sensorsKey) ?? [] }
        set { save(newValue, sensorsKey) }
    }

    /// Fresh readings per device for the last 7 days, oldest first.
    public var history: [String: [HistoryPoint]] {
        get { load(historyKey) ?? [:] }
        set { save(newValue, historyKey) }
    }

    var importedKeys: Set<String> {
        get { load("importedKeys") ?? [] }
        set { save(newValue, "importedKeys") }
    }

    public func record(_ readings: [Reading], now: Date) {
        let cutoff = now.addingTimeInterval(-historyWindow)
        var h = history
        for r in readings {
            var points = h[r.sensor.device] ?? []
            if !points.contains(where: { $0.date == r.fetchedAt }) {
                points.append(HistoryPoint(date: r.fetchedAt, humidity: r.humidity, tempC: r.tempC))
            }
            h[r.sensor.device] = points.filter { $0.date >= cutoff }.sorted { $0.date < $1.date }
        }
        for (k, v) in h { h[k] = v.filter { $0.date >= cutoff } }
        history = h
    }

    private func load<T: Decodable>(_ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
    private func save<T: Encodable>(_ value: T, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }
}

public let historyWindow: TimeInterval = 7 * 86400

public struct HistoryPoint: Codable, Equatable, Sendable {
    public let date: Date
    public let humidity: Double
    public let tempC: Double
    public init(date: Date, humidity: Double, tempC: Double) { self.date = date; self.humidity = humidity; self.tempC = tempC }
}
