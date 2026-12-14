import WidgetKit
import SwiftUI
import AppKit
import GoveeKit

enum Palette {
    static let bg = Color(red: 0.20, green: 0.22, blue: 0.26)
    static let track = Color.white.opacity(0.10)
    static let band = Color(red: 0.36, green: 0.78, blue: 0.55).opacity(0.35)
    static let marker = Color.white
    static let accent = Color(red: 1.0, green: 0.64, blue: 0.30)
    static let alert = Color(red: 1.0, green: 0.38, blue: 0.38)
    static let dim = Color.white.opacity(0.55)
}

struct HygroView: View {
    let entry: HygroEntry
    @Environment(\.widgetFamily) private var family
    private var small: Bool { family == .systemSmall }

    var body: some View {
        VStack(spacing: small ? 8 : 10) {
            if entry.rows.isEmpty {
                Text(entry.error ? "no data" : "…").foregroundStyle(Palette.dim)
            }
            ForEach(entry.rows) { RowView(row: $0, small: small) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) {
            if entry.error {
                Circle().fill(Palette.alert).frame(width: 6, height: 6).offset(x: 4, y: -4)
            }
        }
        .environment(\.colorScheme, .dark)
        .containerBackground(Palette.bg, for: .widget)
    }
}

struct RowView: View {
    let row: Row
    let small: Bool

    var body: some View {
        HStack(spacing: 10) {
            icon.frame(width: 20, height: 42)
            VStack(alignment: .leading, spacing: 1) {
                Text(row.name)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(row.alert ? Palette.alert : Palette.accent)
                    .lineLimit(1)
                Text(row.humidity)
                    .font(.system(size: small ? 20 : 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(row.alert ? Palette.alert : .white)
            }
            .frame(width: small ? 56 : 62, alignment: .leading)
            HumidityBar(row: row).frame(height: 10)
            if !small {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(row.temp).font(.system(size: 13, weight: .medium))
                    Text(row.age).font(.system(size: 10)).foregroundStyle(Palette.dim)
                }
                .frame(width: 42, alignment: .trailing)
            }
        }
        .monospacedDigit()
        .opacity(row.stale ? 0.4 : 1)
    }

    @ViewBuilder private var icon: some View {
        if let name = row.image,
           let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            // Light rim so dark finishes (326ce sunburst) separate from the background.
            Image(nsImage: img).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                .shadow(color: .white.opacity(0.55), radius: 0.6)
                .shadow(color: .white.opacity(0.35), radius: 2.5)
        } else if let icon = row.icon {
            Text(icon).font(.system(size: 18))
        } else {
            Image(systemName: "house.fill").font(.system(size: 13)).foregroundStyle(Palette.dim)
        }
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
                if let lo = row.humMin, let hi = row.humMax {
                    Capsule().fill(Palette.band)
                        .frame(width: max(2, (barFraction(hi) - barFraction(lo)) * w), height: 4)
                        .offset(x: barFraction(lo) * w)
                }
                Capsule().fill(row.alert ? Palette.alert : Palette.marker)
                    .frame(width: 3, height: h)
                    .offset(x: barFraction(row.humidityValue) * w - 1.5)
            }
            .frame(height: h)
        }
    }
}

#Preview(as: .systemMedium) {
    HygroWidget()
} timeline: {
    HygroEntry(date: .now, rows: HygroEntry.sample, error: false)
}
