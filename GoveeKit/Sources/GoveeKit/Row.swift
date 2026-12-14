import Foundation

public struct Row: Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let icon: String?
    public let image: String?
    public let temp: String
    public let humidity: String
    public let humidityValue: Double
    public let humMin: Double?
    public let humMax: Double?
    public let humWarnMin: Double?
    public let humWarnMax: Double?
    public let age: String
    public let alert: Bool
    public let warn: Bool
    public let stale: Bool
    public init(id: String, name: String, icon: String? = nil, image: String? = nil, temp: String, humidity: String,
                humidityValue: Double, humMin: Double? = nil, humMax: Double? = nil,
                humWarnMin: Double? = nil, humWarnMax: Double? = nil, age: String, alert: Bool, warn: Bool = false, stale: Bool) {
        self.humWarnMin = humWarnMin; self.humWarnMax = humWarnMax; self.warn = warn
        self.id = id; self.name = name; self.icon = icon; self.image = image; self.temp = temp
        self.humidity = humidity; self.humidityValue = humidityValue; self.humMin = humMin; self.humMax = humMax
        self.age = age; self.alert = alert; self.stale = stale
    }
}

let staleAfter: TimeInterval = 30 * 60
let defaultPrefix = "Wifi Thermo - "

/// Humidity bar scale: 25–75 %, shared by every row so bars compare at a glance.
public let barScale: ClosedRange<Double> = 25...75

public func barFraction(_ humidity: Double) -> Double {
    min(1, max(0, (humidity - barScale.lowerBound) / (barScale.upperBound - barScale.lowerBound)))
}

public func rows(from snapshot: Snapshot, config: Config, now: Date) -> [Row] {
    snapshot.readings.map { r in
        let s = config.sensors[r.sensor.name] ?? SensorSettings()
        let t = config.unit == .F ? r.tempC * 9 / 5 + 32 : r.tempC
        // Temperature limits are written in the display unit.
        let alert = [s.tempMin.map { t < $0 }, s.tempMax.map { t > $0 },
                     s.humMin.map { r.humidity < $0 }, s.humMax.map { r.humidity > $0 }]
            .contains(true)
        let warn = !alert && [s.humWarnMin.map { r.humidity < $0 }, s.humWarnMax.map { r.humidity > $0 }].contains(true)
        let ago = now.timeIntervalSince(r.fetchedAt)
        let name = r.sensor.name.hasPrefix(defaultPrefix) ? String(r.sensor.name.dropFirst(defaultPrefix.count)) : r.sensor.name
        return Row(id: r.sensor.device, name: name, icon: s.icon, image: s.image,
                   temp: String(format: "%.1f°", t),
                   humidity: String(format: "%.0f%%", r.humidity),
                   humidityValue: r.humidity, humMin: s.humMin, humMax: s.humMax,
                   humWarnMin: s.humWarnMin, humWarnMax: s.humWarnMax,
                   age: ago < 60 ? "now" : ago < 3600 ? "\(Int(ago / 60))m" : "\(Int(ago / 3600))h",
                   alert: alert, warn: warn, stale: ago > staleAfter)
    }
    .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
}
