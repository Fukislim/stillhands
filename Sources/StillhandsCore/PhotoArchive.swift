import Foundation

public struct PhotoArchive: Sendable {
    public static let keepMonths = 3

    private let timeZone: TimeZone

    public init(timeZone: TimeZone = .autoupdatingCurrent) { self.timeZone = timeZone }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    public func folderName(for date: Date) -> String { dayFormatter.string(from: date) }

    public func fileName(for date: Date) -> String { formatter("HH-mm-ss").string(from: date) + ".jpg" }

    public func path(for date: Date) -> String { folderName(for: date) + "/" + fileName(for: date) }

    public func expired(_ folders: [String], now: Date) -> [String] {
        guard let cutoff = calendar.date(byAdding: .month, value: -Self.keepMonths, to: calendar.startOfDay(for: now)) else {
            return []
        }
        let days = dayFormatter
        return folders.filter { name in
            guard let day = days.date(from: name), days.string(from: day) == name else { return false }
            return day < cutoff
        }
    }

    private var dayFormatter: DateFormatter { formatter("yyyy-MM-dd") }

    private func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = format
        return f
    }
}
