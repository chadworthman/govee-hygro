import SwiftUI
import Charts
import GoveeKit

/// 7-day humidity line over the sensor's green/yellow bands, zoomed to the sensor's limits.
struct HistoryChart: View {
    let row: Row
    let points: [HistoryPoint]
    let now: Date

    var body: some View {
        let start = now.addingTimeInterval(-historyWindow)
        let domain = chartDomain(humMin: row.humMin, humMax: row.humMax, values: points.map(\.humidity))
        Chart {
            if let lo = row.humMin, let hi = row.humMax {
                RectangleMark(xStart: .value("s", start), xEnd: .value("e", now), yStart: .value("lo", lo), yEnd: .value("hi", hi))
                    .foregroundStyle(row.humWarnMin == nil && row.humWarnMax == nil ? Palette.band.opacity(0.35) : Palette.warnBand.opacity(0.35))
            }
            if row.humWarnMin != nil || row.humWarnMax != nil {
                RectangleMark(xStart: .value("s", start), xEnd: .value("e", now),
                              yStart: .value("lo", row.humWarnMin ?? row.humMin ?? domain.lowerBound),
                              yEnd: .value("hi", row.humWarnMax ?? row.humMax ?? domain.upperBound))
                    .foregroundStyle(Palette.band.opacity(0.45))
            }
            ForEach(points, id: \.date) { p in
                LineMark(x: .value("t", p.date), y: .value("%", p.humidity))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
        .chartXScale(domain: start...now)
        .chartYScale(domain: domain)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) { _ in
                // A line at each midnight, labelled with that day of the month.
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(.white.opacity(0.28))
                AxisTick(length: 3, stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(.white.opacity(0.28))
                AxisValueLabel(format: .dateTime.day(), anchor: .top)
                    .font(.system(size: 9).monospacedDigit())
                    .foregroundStyle(Palette.dim)
            }
        }
        .chartYAxis(.hidden)
        .overlay {
            if points.count < 2 {
                Text("recording…").font(.system(size: 10)).foregroundStyle(Palette.dim)
            }
        }
    }
}
