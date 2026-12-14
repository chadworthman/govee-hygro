import Foundation

public struct Row: Equatable, Sendable, Identifiable {
    public var id: String { name }
    public let name: String
    public let icon: String?
    public let temp: String
    public let humidity: String
    public let age: String
    public let alert: Bool
    public let stale: Bool
    public init(name: String, icon: String?, temp: String, humidity: String, age: String, alert: Bool, stale: Bool) {
        self.name = name; self.icon = icon; self.temp = temp; self.humidity = humidity
        self.age = age; self.alert = alert; self.stale = stale
    }
}

let staleAfter: TimeInterval = 30 * 60
let defaultPrefix = "Wifi Thermo - "

public func rows(from snapshot: Snapshot, config: Config, now: Date) -> [Row] {
    snapshot.readings.map { r in
        let s = config.sensors[r.sensor.name] ?? SensorSettings()
        let t = config.unit == .F ? r.tempC * 9 / 5 + 32 : r.tempC
        // Temperature limits are written in the display unit.
        let alert = [s.tempMin.map { t < $0 }, s.tempMax.map { t > $0 },
                     s.humMin.map { r.humidity < $0 }, s.humMax.map { r.humidity > $0 }]
            .contains(true)
        let ago = now.timeIntervalSince(r.fetchedAt)
        let name = r.sensor.name.hasPrefix(defaultPrefix) ? String(r.sensor.name.dropFirst(defaultPrefix.count)) : r.sensor.name
        return Row(name: name, icon: s.icon,
                   temp: String(format: "%.1f°", t),
                   humidity: String(format: "%.0f%%", r.humidity),
                   age: ago < 60 ? "now" : ago < 3600 ? "\(Int(ago / 60))m" : "\(Int(ago / 3600))h",
                   alert: alert, stale: ago > staleAfter)
    }
    .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
}
