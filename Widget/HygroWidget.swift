import WidgetKit
import SwiftUI
import GoveeKit

struct HygroEntry: TimelineEntry {
    let date: Date
    let rows: [Row]
    let error: Bool
}

struct Provider: TimelineProvider {
    static let refresh: TimeInterval = 15 * 60

    func placeholder(in context: Context) -> HygroEntry {
        HygroEntry(date: .now, rows: [
            Row(name: "214e", icon: "🎸", temp: "21.2°", humidity: "55%", age: "4m", alert: false, stale: false),
            Row(name: "326ce", icon: "🎸", temp: "20.7°", humidity: "56%", age: "4m", alert: false, stale: false),
            Row(name: "Office", icon: nil, temp: "22.0°", humidity: "53%", age: "4m", alert: false, stale: false),
        ], error: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (HygroEntry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)); return }
        nonisolated(unsafe) let done = completion
        Task { done(await load()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HygroEntry>) -> Void) {
        nonisolated(unsafe) let done = completion
        Task {
            let entry = await load()
            done(Timeline(entries: [entry], policy: .after(entry.date.addingTimeInterval(Self.refresh))))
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
        return HygroEntry(date: now, rows: rows(from: snap, config: config, now: now), error: snap.error)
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
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
