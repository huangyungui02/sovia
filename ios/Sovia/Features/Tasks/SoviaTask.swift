import Foundation
import SwiftData

enum TaskCadence: String, Codable, CaseIterable {
    case oneTime
    case daily
    case weekly
    case monthly
    case yearly
}

private enum SoviaTaskTemplate: String {
    case knowYourself
    case checkIn
    case weeklyReview
    case monthlyReflection
    case yearInReview
}

@Model
final class SoviaTask {
    @Attribute(.unique) var id: UUID
    var title: String
    var prompt: String
    var cadenceRawValue: String
    var startDate: Date
    var createdAt: Date
    var completedAt: Date?
    var templateRawValue: String?

    init(
        id: UUID = UUID(),
        title: String,
        prompt: String,
        cadence: TaskCadence,
        startDate: Date,
        createdAt: Date = .now,
        completedAt: Date? = nil,
        templateRawValue: String? = nil
    ) {
        self.id = id
        self.title = title
        self.prompt = prompt
        cadenceRawValue = cadence.rawValue
        self.startDate = Calendar.current.startOfDay(for: startDate)
        self.createdAt = createdAt
        self.completedAt = completedAt
        self.templateRawValue = templateRawValue
    }

    var cadence: TaskCadence {
        TaskCadence(rawValue: cadenceRawValue) ?? .oneTime
    }

    var displayTitle: String {
        switch SoviaTaskTemplate(rawValue: templateRawValue ?? "") {
        case .knowYourself: String(localized: "Know Yourself")
        case .checkIn: String(localized: "Check-in")
        case .weeklyReview: String(localized: "Weekly Review")
        case .monthlyReflection: String(localized: "Monthly Reflection")
        case .yearInReview: String(localized: "Year in Review")
        case nil: title
        }
    }

    var sessionPrompt: String {
        switch SoviaTaskTemplate(rawValue: templateRawValue ?? "") {
        case .knowYourself:
            String(localized: "Help me begin knowing myself. Guide me one question at a time to understand who I am, what matters to me, and what I hope to change. Start gently with what feels most relevant right now.")
        case .checkIn:
            String(localized: "Guide me through today's check-in, one question at a time. Help me look at what happened today and how I am right now. Use my recent actions and memories when relevant.")
        case .weeklyReview:
            String(localized: "Guide me through a review of the past week, one question at a time. Help me notice what kept showing up and what it may be telling me.")
        case .monthlyReflection:
            String(localized: "Guide me through a reflection on the past month, one question at a time. Help me understand what has been changing in me and in my life recently.")
        case .yearInReview:
            String(localized: "Guide me through a review of the past year, one question at a time. Help me understand the person I have become over the course of this year.")
        case nil:
            prompt
        }
    }

    func occurs(on date: Date, today: Date = .now, calendar: Calendar = .current) -> Bool {
        let day = calendar.startOfDay(for: date)
        let firstDay = calendar.startOfDay(for: startDate)

        if cadence == .oneTime {
            if let completedAt {
                return calendar.isDate(completedAt, inSameDayAs: day)
            }
            let effectiveDay = max(firstDay, calendar.startOfDay(for: today))
            return calendar.isDate(day, inSameDayAs: effectiveDay)
        }

        guard day >= firstDay else { return false }
        switch cadence {
        case .oneTime:
            return false
        case .daily:
            return true
        case .weekly:
            return calendar.dateComponents([.day], from: firstDay, to: day).day.map { $0.isMultiple(of: 7) } ?? false
        case .monthly:
            return Self.recursMonthly(from: firstDay, on: day, calendar: calendar)
        case .yearly:
            return Self.recursYearly(from: firstDay, on: day, calendar: calendar)
        }
    }

    func markCompleted(at date: Date) {
        guard cadence == .oneTime, completedAt == nil else { return }
        completedAt = date
    }

    static func onboardingTasks(on date: Date = .now) -> [SoviaTask] {
        let day = Calendar.current.startOfDay(for: date)
        return [
            SoviaTask(
                title: String(localized: "Know Yourself"),
                prompt: String(localized: "Help me begin knowing myself. Guide me one question at a time to understand who I am, what matters to me, and what I hope to change. Start gently with what feels most relevant right now."),
                cadence: .oneTime,
                startDate: day,
                createdAt: date,
                templateRawValue: SoviaTaskTemplate.knowYourself.rawValue
            ),
            SoviaTask(
                title: String(localized: "Check-in"),
                prompt: String(localized: "Guide me through today's check-in, one question at a time. Help me look at what happened today and how I am right now. Use my recent actions and memories when relevant."),
                cadence: .daily,
                startDate: day,
                createdAt: date,
                templateRawValue: SoviaTaskTemplate.checkIn.rawValue
            ),
            SoviaTask(
                title: String(localized: "Weekly Review"),
                prompt: String(localized: "Guide me through a review of the past week, one question at a time. Help me notice what kept showing up and what it may be telling me."),
                cadence: .weekly,
                startDate: day,
                createdAt: date,
                templateRawValue: SoviaTaskTemplate.weeklyReview.rawValue
            ),
            SoviaTask(
                title: String(localized: "Monthly Reflection"),
                prompt: String(localized: "Guide me through a reflection on the past month, one question at a time. Help me understand what has been changing in me and in my life recently."),
                cadence: .monthly,
                startDate: day,
                createdAt: date,
                templateRawValue: SoviaTaskTemplate.monthlyReflection.rawValue
            ),
            SoviaTask(
                title: String(localized: "Year in Review"),
                prompt: String(localized: "Guide me through a review of the past year, one question at a time. Help me understand the person I have become over the course of this year."),
                cadence: .yearly,
                startDate: day,
                createdAt: date,
                templateRawValue: SoviaTaskTemplate.yearInReview.rawValue
            ),
        ]
    }

    private static func recursMonthly(from firstDay: Date, on day: Date, calendar: Calendar) -> Bool {
        let months = calendar.dateComponents([.month], from: firstDay, to: day).month ?? 0
        guard let occurrence = calendar.date(byAdding: .month, value: months, to: firstDay) else { return false }
        return calendar.isDate(occurrence, inSameDayAs: day)
    }

    private static func recursYearly(from firstDay: Date, on day: Date, calendar: Calendar) -> Bool {
        let years = calendar.dateComponents([.year], from: firstDay, to: day).year ?? 0
        guard let occurrence = calendar.date(byAdding: .year, value: years, to: firstDay) else { return false }
        return calendar.isDate(occurrence, inSameDayAs: day)
    }
}
