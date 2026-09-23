import Foundation
import SwiftData

enum TaskCadence: String, Codable, CaseIterable {
    case oneTime
    case daily
}

private enum SoviaTaskTemplate: String {
    case startHere
    case dailyReflection
}

@Model
final class SoviaTask {
    @Attribute(.unique) var id: UUID
    var title: String
    var userDescription: String?
    var prompt: String
    var cadenceRawValue: String
    var startDate: Date
    var createdAt: Date
    var completedAt: Date?
    var templateRawValue: String?

    init(
        id: UUID = UUID(),
        title: String,
        userDescription: String? = nil,
        prompt: String,
        cadence: TaskCadence,
        startDate: Date,
        createdAt: Date = .now,
        completedAt: Date? = nil,
        templateRawValue: String? = nil
    ) {
        self.id = id
        self.title = title
        self.userDescription = userDescription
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

    var hasSupportedCadence: Bool {
        TaskCadence(rawValue: cadenceRawValue) != nil
    }

    var isStartHere: Bool {
        templateRawValue == SoviaTaskTemplate.startHere.rawValue
    }

    var displayTitle: String {
        switch SoviaTaskTemplate(rawValue: templateRawValue ?? "") {
        case .startHere: String(localized: "Start Here")
        case .dailyReflection: String(localized: "Daily Reflection")
        case nil: title
        }
    }

    var displayDescription: String {
        switch SoviaTaskTemplate(rawValue: templateRawValue ?? "") {
        case .startHere:
            String(localized: "Talk about what matters most to you right now.")
        case .dailyReflection:
            String(localized: "Reflect on what mattered today.")
        case nil:
            userDescription ?? String(localized: "Take a little time to explore this part of yourself with Sovia.")
        }
    }

    var sessionPrompt: String {
        switch SoviaTaskTemplate(rawValue: templateRawValue ?? "") {
        case .startHere:
            String(localized: "Begin with the user's onboarding memory about why they came to Sovia. Help them explore the situation, hopes, or tensions behind it and identify what feels most important to understand or change. Follow the most meaningful thread instead of covering every selected purpose. Ask one question at a time.")
        case .dailyReflection:
            String(localized: "Help me reflect on today: what happened, how it affected me, and what deserves my attention now. Use my recent actions and memories when relevant. Offer observations, connections, or suggestions when useful instead of relying only on questions.")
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
                title: String(localized: "Start Here"),
                prompt: String(localized: "Begin with the user's onboarding memory about why they came to Sovia. Help them explore the situation, hopes, or tensions behind it and identify what feels most important to understand or change. Follow the most meaningful thread instead of covering every selected purpose. Ask one question at a time."),
                cadence: .oneTime,
                startDate: day,
                createdAt: date,
                templateRawValue: SoviaTaskTemplate.startHere.rawValue
            ),
            SoviaTask(
                title: String(localized: "Daily Reflection"),
                prompt: String(localized: "Help me reflect on today: what happened, how it affected me, and what deserves my attention now. Use my recent actions and memories when relevant. Offer observations, connections, or suggestions when useful instead of relying only on questions."),
                cadence: .daily,
                startDate: day,
                createdAt: date,
                templateRawValue: SoviaTaskTemplate.dailyReflection.rawValue
            ),
        ]
    }
}
