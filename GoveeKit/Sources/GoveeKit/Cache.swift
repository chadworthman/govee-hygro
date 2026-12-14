import Foundation

/// Last good reading per device and the last device list, as JSON in UserDefaults.
public final class ReadingCache: @unchecked Sendable {
    private let defaults: UserDefaults
    private let readingsKey = "readings", sensorsKey = "sensors"

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public var readings: [String: Reading] {
        get { load(readingsKey) ?? [:] }
        set { save(newValue, readingsKey) }
    }

    public var sensors: [Sensor] {
        get { load(sensorsKey) ?? [] }
        set { save(newValue, sensorsKey) }
    }

    private func load<T: Decodable>(_ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
    private func save<T: Encodable>(_ value: T, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }
}
