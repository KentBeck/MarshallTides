import Foundation

/// The one place the app knows about: NOAA subordinate station,
/// Marshall, Tomales Bay. Times are always Pacific.
enum Station {
    static let id = "9415339"
    static let name = "Marshall, Tomales Bay"
    static let shortName = "Marshall"
    static let latitude = 38.1616
    static let longitude = -122.8886
    // NOAA hi/lo prediction extremes, 2008–2026, feet above MLLW (not observed records).
    static let predictedLow = -2.050
    static let predictedHigh = 6.641
    static let timeZone = TimeZone(identifier: "America/Los_Angeles")!

    /// Change this to match your team's App Group (also in the entitlements files).
    static let appGroup = "group.com.kentbeck.marshalltides"

    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        return c
    }

    static func startOfDay(_ date: Date) -> Date { calendar.startOfDay(for: date) }
    static func addDays(_ n: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: n, to: startOfDay(date)) ?? date
    }
}
