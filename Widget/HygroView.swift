import WidgetKit
import SwiftUI
import AppKit
import GoveeKit

enum Palette {
    static let bg = Color(red: 0.20, green: 0.22, blue: 0.26)
    static let track = Color.white.opacity(0.10)
    static let band = Color(red: 0.30, green: 0.55, blue: 0.42)
    static let marker = Color.white
    static let accent = Color(red: 1.0, green: 0.64, blue: 0.30)
    static let alert = Color(red: 1.0, green: 0.38, blue: 0.38)
    static let warn = Color(red: 1.0, green: 0.85, blue: 0.30)
    static let warnBand = Color(red: 0.62, green: 0.54, blue: 0.24)
    static let dim = Color.white.opacity(0.55)
}

struct HygroView: View {
    let entry: HygroEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        HygroContent(rows: entry.rows, history: entry.history, date: entry.date, error: entry.error,
                     small: family == .systemSmall, large: family == .systemLarge, wide: family == .systemExtraLarge)
            .containerBackground(Palette.bg, for: .widget)
    }
}

/// Widget body without WidgetKit dependencies, so it can be rendered offscreen for previews.
struct HygroContent: View {
    let rows: [Row]
    let history: [String: [HistoryPoint]]
    let date: Date
    let error: Bool
    let small: Bool
    let large: Bool
    var wide: Bool = false

    var body: some View {
        // Size everything from the space WidgetKit actually gives us, so no family overflows.
        GeometryReader { g in
            let n = CGFloat(max(rows.count, 1))
            let gap: CGFloat = large ? 8 : wide ? 10 : 4
            let block = (g.size.height - gap * (n - 1)) / n
            let rowH = min(wide ? 56 : 46, block)
            VStack(spacing: gap) {
                if rows.isEmpty {
                    Text(error ? "no data" : "…").foregroundStyle(Palette.dim)
                }
                ForEach(rows) { row in
                    if wide {
                        // Extra-large: full row with bar, graph beside it at the full block height.
                        HStack(spacing: 14) {
                            RowView(row: row, small: false, iconHeight: rowH).frame(width: 320, height: rowH)
                            HistoryChart(row: row, points: history[row.id] ?? [], now: date).frame(height: block)
                        }
                    } else if large {
                        // Large: compact block (no bar; the graph shows the bands) with the graph beside it.
                        HStack(spacing: 10) {
                            CompactRow(row: row, iconHeight: min(44, block * 0.62)).frame(width: 128)
                            HistoryChart(row: row, points: history[row.id] ?? [], now: date).frame(height: block)
                        }
                    } else {
                    VStack(spacing: 2) {
                        RowView(row: row, small: small, iconHeight: rowH).frame(height: rowH)
                        if large {
                            HistoryChart(row: row, points: history[row.id] ?? [], now: date)
                                .frame(height: max(16, block - rowH - 2))
                                .padding(.leading, rowH + 10)
                        }
                    }
                    }
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) {
            if error {
                Circle().fill(Palette.alert).frame(width: 6, height: 6).offset(x: 4, y: -4)
            }
        }
        .environment(\.colorScheme, .dark)
    }
}

struct RowView: View {
    let row: Row
    let small: Bool
    var iconHeight: CGFloat = 46
    private var dimmed: Bool { row.stale || row.offline }

    var body: some View {
        HStack(spacing: 10) {
            icon.frame(width: iconHeight, height: iconHeight).opacity(dimmed ? 0.4 : 1)
            VStack(alignment: .leading, spacing: 1) {
                Text(row.name)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(row.alert ? Palette.alert : Palette.accent)
                    .lineLimit(1)
                Text(row.humidity)
                    .font(.system(size: small ? 20 : 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(row.alert ? Palette.alert : row.warn ? Palette.warn : .white)
            }
            .frame(width: small ? 56 : 62, alignment: .leading)
            .opacity(dimmed ? 0.4 : 1)
            HumidityBar(row: row).frame(height: 10).opacity(dimmed ? 0.4 : 1)
            if !small {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(row.temp).font(.system(size: 13, weight: .medium)).opacity(dimmed ? 0.4 : 1)
                    if row.offline {
                        Text("offline").font(.system(size: 10, weight: .bold)).foregroundStyle(Palette.alert)
                    } else {
                        Text(row.age).font(.system(size: 10)).foregroundStyle(Palette.dim).opacity(dimmed ? 0.4 : 1)
                    }
                }
                .frame(width: 42, alignment: .trailing)
            }
        }
        .monospacedDigit()
    }

    @ViewBuilder var icon: some View {
        if let name = row.image,
           let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            // Light rim so dark finishes (326ce sunburst) separate from the background.
            // Optionally tilted (guitars at 45°, headstock up-right); scaled so the diagonal fits the row.
            Image(nsImage: img).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                .frame(width: row.tilt == 0 ? iconHeight * 0.75 : nil, height: row.tilt == 0 ? nil : iconHeight * 1.12)
                .rotationEffect(.degrees(row.tilt))
                .shadow(color: .white.opacity(0.55), radius: 0.6)
                .shadow(color: .white.opacity(0.35), radius: 2.5)
        } else if let icon = row.icon {
            Text(icon).font(.system(size: 18))
        } else {
            Image(systemName: "laptopcomputer").font(.system(size: 20)).foregroundStyle(Palette.dim)
        }
    }
}

/// Large-widget block: photo, name, big humidity, temp · age underneath.
struct CompactRow: View {
    let row: Row
    let iconHeight: CGFloat
    private var dimmed: Bool { row.stale || row.offline }

    var body: some View {
        HStack(spacing: 8) {
            RowView(row: row, small: true, iconHeight: iconHeight).icon
                .frame(width: iconHeight, height: iconHeight).opacity(dimmed ? 0.4 : 1)
            VStack(alignment: .leading, spacing: 1) {
                Text(row.name).font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(row.alert ? Palette.alert : Palette.accent).lineLimit(1)
                Text(row.humidity).font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(row.alert ? Palette.alert : row.warn ? Palette.warn : .white)
                if row.offline {
                    Text("offline").font(.system(size: 10, weight: .bold)).foregroundStyle(Palette.alert)
                } else {
                    Text("\(row.temp) · \(row.age)").font(.system(size: 10)).foregroundStyle(Palette.dim)
                }
            }
            .opacity(row.offline ? 1 : dimmed ? 0.4 : 1)
        }
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Track across the shared 25–75 % scale, the target range shaded, a tick at the current reading.
struct HumidityBar: View {
    let row: Row

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.track).frame(height: 4)
                // Outer limits yellow when an inner (ideal) range exists, which is drawn green on top.
                if let lo = row.humMin, let hi = row.humMax {
                    band(lo, hi, row.humWarnMin == nil && row.humWarnMax == nil ? Palette.band : Palette.warnBand, w)
                }
                if row.humWarnMin != nil || row.humWarnMax != nil {
                    band(row.humWarnMin ?? row.humMin ?? barScale.lowerBound,
                         row.humWarnMax ?? row.humMax ?? barScale.upperBound, Palette.band, w)
                }
                Capsule().fill(row.alert ? Palette.alert : row.warn ? Palette.warn : Palette.marker)
                    .frame(width: 3, height: h)
                    .offset(x: barFraction(row.humidityValue) * w - 1.5)
            }
            .frame(height: h)
        }
    }

    private func band(_ lo: Double, _ hi: Double, _ color: Color, _ w: CGFloat) -> some View {
        Capsule().fill(color)
            .frame(width: max(2, (barFraction(hi) - barFraction(lo)) * w), height: 4)
            .offset(x: barFraction(lo) * w)
    }
}

#Preview(as: .systemLarge) {
    HygroWidget()
} timeline: {
    HygroEntry(date: .now, rows: HygroEntry.sample, error: false)
}
