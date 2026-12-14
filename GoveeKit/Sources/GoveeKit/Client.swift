import Foundation

public protocol Transport: Sendable {
    func send(_ req: URLRequest) async throws -> (Data, HTTPURLResponse)
}

public struct URLSessionTransport: Transport {
    public init() {}
    public func send(_ req: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw GoveeError.badResponse }
        return (data, http)
    }
}

public struct Snapshot: Codable, Equatable, Sendable {
    public let readings: [Reading]
    /// True when any part of this snapshot came from cache instead of a fresh call.
    public let error: Bool
    /// Last 7 days of fresh readings per device id.
    public let history: [String: [HistoryPoint]]
    /// Device ids Govee reported as offline on this fetch.
    public let offline: Set<String>
    public init(readings: [Reading], error: Bool, history: [String: [HistoryPoint]] = [:], offline: Set<String> = []) {
        self.readings = readings; self.error = error; self.history = history; self.offline = offline
    }
}

public final class GoveeClient: Sendable {
    static let base = URL(string: "https://openapi.api.govee.com/router/api/v1")!
    private let apiKey: String
    private let transport: Transport
    private let cache: ReadingCache
    private let now: @Sendable () -> Date

    public init(apiKey: String, transport: Transport = URLSessionTransport(),
                cache: ReadingCache = ReadingCache(), now: @escaping @Sendable () -> Date = { Date() }) {
        self.apiKey = apiKey; self.transport = transport; self.cache = cache; self.now = now
    }

    /// Fresh readings where possible; cached ones (with their original time) where not.
    public func snapshot() async -> Snapshot {
        var failed = false
        var sensors: [Sensor]
        do {
            sensors = try parseSensors(try await call("user/devices", body: nil))
            cache.sensors = sensors
        } catch {
            sensors = cache.sensors
            failed = true
        }

        let at = now()
        enum Outcome: Sendable { case reading(Reading), offline(String), failed }
        let outcomes = await withTaskGroup(of: Outcome.self) { group in
            for s in sensors {
                group.addTask { [self] in
                    let body = ["requestId": UUID().uuidString, "payload": ["sku": s.sku, "device": s.device]] as [String: Any]
                    guard let json = try? JSONSerialization.data(withJSONObject: body),
                          let data = try? await self.call("device/state", body: json) else { return .failed }
                    do { return .reading(try parseReading(data, sensor: s, at: at)) }
                    catch GoveeError.offline { return .offline(s.device) }
                    catch { return .failed }
                }
            }
            var out: [Outcome] = []
            for await o in group { out.append(o) }
            return out
        }
        let fresh = outcomes.compactMap { if case .reading(let r) = $0 { r } else { nil } }
        let offline = Set(outcomes.compactMap { if case .offline(let d) = $0 { d } else { nil } })

        var stored = cache.readings
        for r in fresh { stored[r.sensor.device] = r }
        cache.readings = stored
        cache.record(fresh, now: at)
        if fresh.count < sensors.count { failed = true }

        let readings = sensors.compactMap { stored[$0.device] }
        return Snapshot(readings: readings, error: failed, history: cache.history, offline: offline)
    }

    private func call(_ path: String, body: Data?) async throws -> Data {
        var req = URLRequest(url: Self.base.appending(path: path), timeoutInterval: 15)
        req.setValue(apiKey, forHTTPHeaderField: "Govee-API-Key")
        if let body {
            req.httpMethod = "POST"
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, resp) = try await transport.send(req)
        guard resp.statusCode == 200 else { throw GoveeError.http(resp.statusCode) }
        return data
    }
}
