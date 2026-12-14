import WidgetKit
import SwiftUI
import GoveeKit

struct HygroView: View {
    let entry: HygroEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    private let accent = Color(red: 1.0, green: 0.62, blue: 0.26)
    private let alertRed = Color(red: 1.0, green: 0.36, blue: 0.36)
    private var small: Bool { family == .systemSmall }

    var body: some View {
        VStack(alignment: .leading, spacing: small ? 6 : 8) {
            if entry.rows.isEmpty {
                Text(entry.error ? "no data" : "…").foregroundStyle(.secondary)
            }
            ForEach(entry.rows) { row in line(row) }
        }
        .font(.system(size: small ? 13 : 15, weight: .medium, design: .monospaced))
        .monospacedDigit()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) {
            if entry.error {
                Text("!").font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(alertRed).offset(x: 6, y: -8)
            }
        }
        .containerBackground(for: .widget) {
            scheme == .dark ? Color(red: 0.19, green: 0.21, blue: 0.24) : Color(red: 0.95, green: 0.95, blue: 0.94)
        }
    }

    @ViewBuilder private func line(_ row: Row) -> some View {
        HStack(spacing: 8) {
            Text(row.icon ?? " ").frame(width: 18)
            Text(row.name).foregroundStyle(row.alert ? alertRed : accent)
                .lineLimit(1).truncationMode(.tail)
            Spacer(minLength: 4)
            if !small { Text(row.temp) }
            Text(row.humidity).foregroundStyle(row.alert ? alertRed : .primary)
                .fontWeight(row.alert ? .bold : .medium)
            if !small { Text(row.age).foregroundStyle(.secondary).frame(width: 34, alignment: .trailing) }
        }
        .opacity(row.stale ? 0.45 : 1)
    }
}

#Preview(as: .systemMedium) {
    HygroWidget()
} timeline: {
    HygroEntry(date: .now, rows: [
        Row(name: "214e", icon: "🎸", temp: "21.2°", humidity: "55%", age: "4m", alert: false, stale: false),
        Row(name: "326ce", icon: "🎸", temp: "20.7°", humidity: "58%", age: "4m", alert: true, stale: false),
        Row(name: "Office", icon: nil, temp: "22.0°", humidity: "53%", age: "41m", alert: false, stale: true),
    ], error: true)
}
