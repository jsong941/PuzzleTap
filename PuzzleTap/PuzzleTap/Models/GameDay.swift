import Foundation

// Fixed Gregorian calendar: device calendars such as Buddhist or Hebrew would otherwise
// change the daily seed, the day number and the storage keys.
enum GameDay {
    static let calendar = Calendar(identifier: .gregorian)

    static func format(_ date: Date, _ dateFormat: String = "yyyyMMdd") -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = dateFormat
        return f.string(from: date)
    }

    static func index(of day: String) -> Int? {
        guard day.count == 8, let value = Int(day) else { return nil }
        var utc = calendar
        utc.timeZone = .gmt
        let components = DateComponents(year: value / 10_000, month: value / 100 % 100, day: value % 100)
        guard let date = utc.date(from: components) else { return nil }
        return Int((date.timeIntervalSinceReferenceDate / 86_400).rounded(.down))
    }
}
