import Foundation

enum ReviewKind: String, CaseIterable, Codable {
    case weekly, monthly, yearly

    var calendarComponent: Calendar.Component {
        switch self {
        case .weekly: .weekOfYear
        case .monthly: .month
        case .yearly: .year
        }
    }

    var title: String {
        switch self {
        case .weekly: String(localized: "Weekly review")
        case .monthly: String(localized: "Monthly review")
        case .yearly: String(localized: "Yearly review")
        }
    }

    var createTitle: String {
        switch self {
        case .weekly: String(localized: "Create weekly review")
        case .monthly: String(localized: "Create monthly review")
        case .yearly: String(localized: "Create yearly review")
        }
    }
}

struct ReviewPeriod: Hashable, Identifiable {
    let start: Date
    let end: Date
    let kind: ReviewKind

    init(start: Date, end: Date, kind: ReviewKind) {
        self.start = start
        self.end = end
        self.kind = kind
    }

    var id: String { "\(kind.rawValue):\(start.timeIntervalSince1970)" }

    static func scheduled(on date: Date, kind: ReviewKind,
                          calendar: Calendar = .current) -> ReviewPeriod? {
        guard let interval = calendar.dateInterval(of: kind.calendarComponent, for: date),
              let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end),
              calendar.isDate(date, inSameDayAs: lastDay) else { return nil }
        return ReviewPeriod(start: interval.start, end: interval.end, kind: kind)
    }

    func contains(_ date: Date) -> Bool { date >= start && date < end }

    func isDue(at now: Date = .now, calendar: Calendar = .current) -> Bool {
        calendar.startOfDay(for: end.addingTimeInterval(-1)) <= calendar.startOfDay(for: now)
    }

    func isProfileUpdateDay(at now: Date = .now, calendar: Calendar = .current) -> Bool {
        calendar.isDate(now, inSameDayAs: end.addingTimeInterval(-1))
    }
}

extension ReviewPeriod {
    func formattedDateRange(locale: Locale = .current, calendar: Calendar = .current) -> String {
        if kind != .weekly {
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.setLocalizedDateFormatFromTemplate(kind == .monthly ? "yMMMM" : "y")
            return formatter.string(from: start)
        }
        let formatter = DateIntervalFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateTemplate = "yMMMd"
        let lastDay = end.addingTimeInterval(-1)
        return formatter.string(from: start, to: lastDay)
    }
}
