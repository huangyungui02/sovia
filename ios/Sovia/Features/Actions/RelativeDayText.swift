import Foundation

enum RelativeDayText {
    static func format(
        _ date: Date,
        relativeTo referenceDate: Date,
        locale: Locale,
        calendar: Calendar = .current
    ) -> String {
        let referenceDay = calendar.startOfDay(for: referenceDate)
        let targetDay = calendar.startOfDay(for: date)
        let dayOffset = calendar.dateComponents([.day], from: referenceDay, to: targetDay).day ?? 0
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.unitsStyle = .full
        formatter.dateTimeStyle = .named
        return formatter.localizedString(from: DateComponents(day: dayOffset))
    }
}
