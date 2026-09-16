#if DEBUG
import Foundation
import SwiftData

@MainActor
enum PreviewData {
    static func makeSparseProfileContainer() -> ModelContainer {
        let schema = Schema([ReflectionProfile.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container: ModelContainer

        do {
            container = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create sparse profile preview: \(error)")
        }

        container.mainContext.insert(
            ReflectionProfile(
                chapter: "",
                chapterDetail: "",
                matters: [],
                goals: [],
                patterns: ["I take time to consider a decision."],
                tensions: []
            )
        )
        return container
    }

    static func makeModelContainer() -> ModelContainer {
        let schema = Schema([
            ActionItem.self,
            MemoryEntry.self,
            ReflectionProfile.self,
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container: ModelContainer

        do {
            container = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create preview ModelContainer: \(error)")
        }

        let context = container.mainContext
        makeActions().forEach(context.insert)
        makeMemories().forEach(context.insert)
        context.insert(makeProfile())

        return container
    }

    private static func makeActions() -> [ActionItem] {
        let calendar = Calendar.current
        return [
            ActionItem(title: "Validate if I can earn my first income from indie hacking", dueDate: calendar.date(byAdding: .day, value: 6, to: .now) ?? .now),
            ActionItem(title: "Reach out to 3 people for honest feedback", dueDate: calendar.date(byAdding: .day, value: 11, to: .now) ?? .now),
            ActionItem(title: "Spend 1 hour reading about a different perspective", dueDate: calendar.date(byAdding: .day, value: 4, to: .now) ?? .now),
            ActionItem(
                title: "Write down what I value most",
                dueDate: calendar.date(byAdding: .day, value: -4, to: .now) ?? .now,
                isComplete: true,
                completedAt: calendar.date(byAdding: .day, value: -1, to: .now)
            ),
            ActionItem(
                title: "Review my current financial picture",
                dueDate: calendar.date(byAdding: .day, value: -6, to: .now) ?? .now,
                isComplete: true,
                completedAt: calendar.date(byAdding: .day, value: -3, to: .now)
            ),
            ActionItem(
                title: "Join another networking event this month",
                dueDate: calendar.date(byAdding: .day, value: 9, to: .now) ?? .now,
                isAbandoned: true,
                cancellationReason: "It no longer supports the customer conversations I need right now.",
                abandonedAt: calendar.date(byAdding: .day, value: -2, to: .now)
            ),
        ]
    }

    private static func makeMemories() -> [MemoryEntry] {
        let calendar = Calendar.current
        return [
            MemoryEntry(
                date: calendar.date(byAdding: .day, value: -2, to: .now) ?? .now,
                title: "I'm more afraid of wasting time than of failure.",
                detail: "What worries you most isn't short-term income, but the possibility of looking back and feeling you chose the wrong path.",
                category: .insight,
                conversation: [
                    ReflectionTurn(
                        userMessage: "I'm torn between a stable job and continuing to build my own product.",
                        coachResponse: "When you imagine choosing stability, what are you most afraid you would leave unexplored?"
                    ),
                    ReflectionTurn(
                        userMessage: "That I'll look back and realize I never really tried.",
                        coachResponse: "What would a **real attempt** look like if it had a clear boundary rather than requiring an irreversible leap?"
                    ),
                ]
            ),
            MemoryEntry(
                date: calendar.date(byAdding: .day, value: -19, to: .now) ?? .now,
                title: "I need market feedback, not more analysis.",
                detail: "You've revisited your product direction multiple times. What you need now is real-world validation.",
                category: .insight,
                conversation: [
                    ReflectionTurn(
                        userMessage: "I keep changing the product direction.",
                        coachResponse: "What evidence would you need from a real person before another round of thinking could genuinely change your decision?"
                    ),
                ]
            ),
            MemoryEntry(date: calendar.date(byAdding: .day, value: -68, to: .now) ?? .now, title: "Freedom matters to me more than stability.", detail: "This theme has come up in different conversations. It seems to be a core value for you.", category: .selfReflection),
            MemoryEntry(date: calendar.date(byAdding: .day, value: -104, to: .now) ?? .now, title: "I tend to overthink when there's no clear feedback.", detail: "When progress feels slow, you often start questioning the entire direction instead of adjusting the execution.", category: .selfReflection),
            MemoryEntry(date: calendar.date(byAdding: .day, value: -135, to: .now) ?? .now, title: "I can ask for support before I have everything figured out.", detail: "A candid conversation with someone you trust could help you feel less alone in an uncertain choice.", category: .connection),
        ]
    }

    private static func makeProfile() -> ReflectionProfile {
        ReflectionProfile(
            biography: "A curious builder who values freedom, creativity, and personal growth. I care about meaningful work and want to make a positive impact.",
            chapter: "Finding My Direction",
            chapterDetail: "Exploring new possibilities, building skills, and getting closer to the life I want.",
            matters: ["Freedom", "Creativity", "Growth", "Meaning", "Positive Impact"],
            goals: ["Build something meaningful", "Improve physical and mental health", "Achieve financial independence"],
            goalHorizons: ["Long-term", "Next 6 months", "Long-term"],
            belief: "Meaning comes from creating something valuable, not just achieving success.",
            patterns: [
                "I analyze possibilities for a long time before taking a first step.",
                "When I get real feedback, I make decisions with more confidence.",
            ],
            strengths: [
                "Curiosity and willingness to learn",
                "Turning complex ideas into practical projects",
                "Staying thoughtful under uncertainty",
            ],
            challenges: [
                "Overthinking when the next step is unclear",
                "Balancing financial security with independence",
            ],
            tensions: ["Freedom  ↔  Security", "Long-term vision  ↔  Short-term income", "Self-expectation  ↔  Reality"]
        )
    }
}
#endif
