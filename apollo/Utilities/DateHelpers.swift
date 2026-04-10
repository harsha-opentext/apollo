import Foundation

enum DateHelpers {
    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private static let readableDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    static func startOfDay(_ date: Date = Date()) -> Date {
        Calendar.current.startOfDay(for: date)
    }

    static func dateString(from date: Date) -> String {
        dayFormatter.string(from: date)
    }

    static func date(from string: String) -> Date? {
        dayFormatter.date(from: string)
    }

    static func timeString(from date: Date = Date()) -> String {
        timeFormatter.string(from: date)
    }

    static func readableDate(_ date: Date) -> String {
        readableDateFormatter.string(from: date)
    }

    static func daysAgo(_ n: Int, from date: Date = Date()) -> Date {
        Calendar.current.date(byAdding: .day, value: -n, to: startOfDay(date))!
    }

    static func isSameDay(_ a: Date, _ b: Date) -> Bool {
        Calendar.current.isDate(a, inSameDayAs: b)
    }

    static func daysBetween(_ from: Date, _ to: Date) -> Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: from)
        let end = cal.startOfDay(for: to)
        return cal.dateComponents([.day], from: start, to: end).day ?? 0
    }
}
