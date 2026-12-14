import Foundation

/// Entry dates every 5 min for an hour, so ages and staleness advance between API refreshes.
public func timelineDates(from start: Date) -> [Date] {
    (0...12).map { start.addingTimeInterval(Double($0) * 300) }
}
