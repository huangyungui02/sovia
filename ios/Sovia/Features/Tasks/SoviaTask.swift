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
        case .monthlyReflection: String(localized: "Monthly Review")
        case .yearInReview: String(localized: "Year in Review")
        case nil: title
        }
    }

    var sessionPrompt: String {
        switch SoviaTaskTemplate(rawValue: templateRawValue ?? "") {
        case .knowYourself:
            String(localized: "Help me examine myself in the spirit of Socrates' call to know yourself. Explore who I am, what I value, the assumptions and contradictions shaping me, and what I may want to change. Respond with thoughtful observations and perspectives; ask questions when they help, but do not only ask questions.")
        case .checkIn:
            String(localized: "Help me reflect on today: what happened, how it affected me, and what deserves my attention now. Use my recent actions and memories when relevant. Offer observations, connections, or suggestions when useful instead of relying only on questions.")
        case .weeklyReview:
            String(localized: "Help me review the past week. Notice what kept recurring, what changed, and what it may be telling me. Offer observations and perspectives, and ask questions only when they move the reflection forward.")
        case .monthlyReflection:
            String(localized: "Help me review the past month. Identify meaningful changes, recurring patterns, tensions, progress, and what may need attention next. Offer observations and perspectives, not just questions.")
        case .yearInReview:
            String(localized: "Help me review the past year. Help me understand what shaped me, how I changed, what I want to carry forward, and what I am ready to leave behind. Offer observations and perspectives, not just questions.")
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
            return Self.isLastDay(of: .weekOfYear, containing: day, calendar: calendar)
        case .monthly:
            return Self.isLastDay(of: .month, containing: day, calendar: calendar)
        case .yearly:
            return Self.isLastDay(of: .year, containing: day, calendar: calendar)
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
                prompt: String(localized: "Help me examine myself in the spirit of Socrates' call to know yourself. Explore who I am, what I value, the assumptions and contradictions shaping me, and what I may want to change. Respond with thoughtful observations and perspectives; ask questions when they help, but do not only ask questions."),
                cadence: .oneTime,
                startDate: day,
                createdAt: date,
                templateRawValue: SoviaTaskTemplate.knowYourself.rawValue
            ),
            SoviaTask(
                title: String(localized: "Check-in"),
                prompt: String(localized: "Help me reflect on today: what happened, how it affected me, and what deserves my attention now. Use my recent actions and memories when relevant. Offer observations, connections, or suggestions when useful instead of relying only on questions."),
                cadence: .daily,
                startDate: day,
                createdAt: date,
                templateRawValue: SoviaTaskTemplate.checkIn.rawValue
            ),
            SoviaTask(
                title: String(localized: "Weekly Review"),
                prompt: String(localized: "Help me review the past week. Notice what kept recurring, what changed, and what it may be telling me. Offer observations and perspectives, and ask questions only when they move the reflection forward."),
                cadence: .weekly,
                startDate: day,
                createdAt: date,
                templateRawValue: SoviaTaskTemplate.weeklyReview.rawValue
            ),
            SoviaTask(
                title: String(localized: "Monthly Review"),
                prompt: String(localized: "Help me review the past month. Identify meaningful changes, recurring patterns, tensions, progress, and what may need attention next. Offer observations and perspectives, not just questions."),
                cadence: .monthly,
                startDate: day,
                createdAt: date,
                templateRawValue: SoviaTaskTemplate.monthlyReflection.rawValue
            ),
            SoviaTask(
                title: String(localized: "Year in Review"),
                prompt: String(localized: "Help me review the past year. Help me understand what shaped me, how I changed, what I want to carry forward, and what I am ready to leave behind. Offer observations and perspectives, not just questions."),
                cadence: .yearly,
                startDate: day,
                createdAt: date,
                templateRawValue: SoviaTaskTemplate.yearInReview.rawValue
            ),
        ]
    }

    private static func isLastDay(
        of component: Calendar.Component,
        containing day: Date,
        calendar: Calendar
    ) -> Bool {
        guard
            let interval = calendar.dateInterval(of: component, for: day),
            let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end)
        else { return false }
        return calendar.isDate(lastDay, inSameDayAs: day)
    }
}
