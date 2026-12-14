import WidgetKit
import SwiftUI
import GoveeKit

struct HygroEntry: TimelineEntry {
    let date: Date
    let rows: [Row]
    let error: Bool
    var snapshot: Snapshot? = nil
    var config: Config? = nil
    var history: [String: [HistoryPoint]] { snapshot?.history ?? [:] }

    static let sample: [Row] = [
        Row(id: "1", name: "214e", icon: "🎸", image: "214e", temp: "21.2°", humidity: "50%", humidityValue: 50, humMin: 40, humMax: 60, humWarnMin: 45, humWarnMax: 55, age: "4m", alert: false, stale: false),
        Row(id: "2", name: "326ce", icon: "🎸", image: "326ce", temp: "20.7°", humidity: "56%", humidityValue: 55.7, humMin: 40, humMax: 60, humWarnMin: 45, humWarnMax: 55, age: "4m", alert: false, warn: true, stale: false),
        Row(id: "3", name: "Office", temp: "21.9°", humidity: "53%", humidityValue: 52.9, humMin: 30, humMax: 60, age: "4m", alert: false, stale: false),
    ]
}

struct Provider: TimelineProvider {
    static let refresh: TimeInterval = 15 * 60

    func placeholder(in context: Context) -> HygroEntry {
        HygroEntry(date: .now, rows: HygroEntry.sample, error: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (HygroEntry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)); return }
        nonisolated(unsafe) let done = completion
        Task { done(await load()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HygroEntry>) -> Void) {
        nonisolated(unsafe) let done = completion
        Task {
            let first = await load()
            // Same snapshot re-rendered every 5 min so ages tick and stale rows dim even if a reload is late.
            let entries = timelineDates(from: first.date).map { d in
                HygroEntry(date: d, rows: first.snapshot.map { rows(from: $0, config: first.config!, now: d) } ?? first.rows,
                           error: first.error, snapshot: first.snapshot, config: first.config)
            }
            done(Timeline(entries: entries, policy: .after(first.date.addingTimeInterval(Self.refresh))))
        }
    }

    private func load() async -> HygroEntry {
        guard let url = Bundle.main.url(forResource: "Config.local", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let config = try? JSONDecoder().decode(Config.self, from: data) else {
            return HygroEntry(date: .now, rows: [], error: true)
        }
        let snap = await GoveeClient(apiKey: config.apiKey).snapshot()
        let now = Date()
        return HygroEntry(date: now, rows: rows(from: snap, config: config, now: now), error: snap.error,
                          snapshot: snap, config: config)
    }
}

@main
struct HygroWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HygroWidget", provider: Provider()) { entry in
            HygroView(entry: entry)
        }
        .configurationDisplayName("Hygro")
        .description("Govee temperature and humidity")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
