import Foundation

/// Parses a Govee app history export ("Timestamp…, Temperature_Celsius…, Relative_Humidity"),
/// keeping the first sample in each `every`-second bucket. Timestamps are local wall-clock time.
public func parseGoveeCSV(_ data: Data, timeZone: TimeZone = .current, every: TimeInterval = 900) throws -> [HistoryPoint] {
    guard var text = String(data: data, encoding: .utf8) else { throw GoveeError.badResponse }
    if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
    let lines = text.split(whereSeparator: \.isNewline)
    guard let header = lines.first, header.hasPrefix("Timestamp"), header.contains("Humidity") else {
        throw GoveeError.badResponse
    }
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = timeZone
    f.dateFormat = "yyyy-MM-dd HH:mm:ss"

    var out: [HistoryPoint] = []
    var lastBucket = -Double.infinity
    for line in lines.dropFirst() {
        let cols = line.split(separator: ",")
        guard cols.count >= 3, let date = f.date(from: String(cols[0])),
              let t = Double(cols[1]), let h = Double(cols[2]) else { continue }
        let bucket = (date.timeIntervalSince1970 / every).rounded(.down)
        guard bucket > lastBucket else { continue }
        lastBucket = bucket
        out.append(HistoryPoint(date: date, humidity: h, tempC: t))
    }
    return out
}

extension ReadingCache {
    /// Merges imported points into a device's history once per `key`. Returns false if already imported.
    @discardableResult
    public func importHistory(_ points: [HistoryPoint], device: String, key: String, now: Date) -> Bool {
        let flag = "imported:" + key
        guard !importedKeys.contains(flag) else { return false }
        let cutoff = now.addingTimeInterval(-historyWindow)
        var h = history
        var merged = h[device] ?? []
        let existing = Set(merged.map(\.date))
        merged += points.filter { !existing.contains($0.date) }
        h[device] = merged.filter { $0.date >= cutoff }.sorted { $0.date < $1.date }
        history = h
        importedKeys.insert(flag)
        return true
    }
}
