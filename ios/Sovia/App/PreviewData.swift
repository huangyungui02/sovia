#if DEBUG
import Foundation
import SwiftData

@MainActor
enum PreviewData {
    static let conversationResponse = """
    Part of you wants to quit because this job has been draining you for a long time. Another part is asking a fair question: would illustration still feel right if it also had to pay the bills?

    **Before deciding whether to leave, what feels most important to understand?**
    """

    static let conversationOptions = [
        "Whether I want this—or just want out",
        "How much money I need before I can take the risk",
        "Whether I can give illustration a real try while I'm still employed",
    ]

    static let mentorConfiguration = MentorConfiguration(
        styles: ["calm", "candid"],
        approaches: ["clarify", "challenge"],
        lenses: ["systems_thinking", "existentialism"]
    )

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
            MentorPreferences.self,
            SoviaTask.self,
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container: ModelContainer

        do {
            container = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create preview ModelContainer: \(error)")
        }

        let context = container.mainContext
        let memories = makeMemories()
        makeActions(memoryID: memories.first?.id).forEach(context.insert)
        memories.forEach(context.insert)
        context.insert(makeProfile())
        context.insert(MentorPreferences(configuration: mentorConfiguration))
        makeTasks().forEach(context.insert)

        return container
    }

    private static func makeTasks() -> [SoviaTask] {
        let now = Date.now
        let day = Calendar.current.startOfDay(for: now)
        let dailyReflection = SoviaTask.onboardingTasks(on: now)[1]

        return [
            SoviaTask(
                title: "Should I leave my job?",
                userDescription: "Explore whether illustration is a path you want—or an escape from work that's draining you.",
                prompt: "Help me separate what I'm moving toward from what I'm trying to escape. Explore whether I want the realities of working as an illustrator, what my current job is costing me, and what I need to learn before deciding whether to leave.",
                cadence: .oneTime,
                startDate: day,
                createdAt: now.addingTimeInterval(-1)
            ),
            dailyReflection,
        ]
    }

    private static func makeActions(memoryID: UUID?) -> [ActionItem] {
        let calendar = Calendar.current
        return [
            ActionItem(title: "Finish one illustration brief as if it were paid work", dueDate: calendar.date(byAdding: .day, value: 4, to: .now) ?? .now, memoryID: memoryID),
            ActionItem(title: "Calculate my bare-minimum monthly budget", dueDate: calendar.date(byAdding: .day, value: 6, to: .now) ?? .now),
            ActionItem(title: "Ask a working illustrator what surprised them", dueDate: calendar.date(byAdding: .day, value: 9, to: .now) ?? .now),
            ActionItem(
                title: "Protect one evening for drawing",
                dueDate: calendar.date(byAdding: .day, value: -4, to: .now) ?? .now,
                isComplete: true,
                completedAt: calendar.date(byAdding: .day, value: -1, to: .now)
            ),
            ActionItem(
                title: "Write down what my current job gives and costs me",
                dueDate: calendar.date(byAdding: .day, value: -6, to: .now) ?? .now,
                isComplete: true,
                completedAt: calendar.date(byAdding: .day, value: -3, to: .now)
            ),
            ActionItem(
                title: "Apply for another operations job",
                dueDate: calendar.date(byAdding: .day, value: 9, to: .now) ?? .now,
                isAbandoned: true,
                cancellationReason: "A different company might change the environment, but not the work I no longer want to do.",
                abandonedAt: calendar.date(byAdding: .day, value: -2, to: .now)
            ),
        ]
    }

    private static func makeMemories() -> [MemoryEntry] {
        let calendar = Calendar.current
        return [
            MemoryEntry(
                date: calendar.date(byAdding: .day, value: -2, to: .now) ?? .now,
                title: "Am I moving toward something—or just trying to get out?",
                summary: "Wanting to leave is real, but it doesn't answer what should come next. Before quitting, give illustration a fair test that includes deadlines, feedback, and the pressure to earn.",
                conversation: [
                    ChatTurn(
                        userMessage: "I keep thinking about quitting my job and trying illustration full time.",
                        coachResponse: "That thought seems to hold both **relief** and **hope**. Which pulls harder right now: getting away from this job, or moving toward illustration?"
                    ),
                    ChatTurn(
                        userMessage: "Honestly, I don't know. I love drawing, but I mostly imagine how relieved I'd feel after handing in my notice.",
                        coachResponse: "Then those may be two different questions. What would let you test illustration seriously **without asking it to rescue you** from your job?"
                    ),
                ],
                category: .chat
            ),
            MemoryEntry(
                date: calendar.date(byAdding: .day, value: -19, to: .now) ?? .now,
                title: "The job follows me home even after I close the laptop.",
                summary: "By Sunday evening, you're already bracing for Monday. The exhaustion is not only about the hours; it comes from spending so much energy on work that feels disconnected from you.",
                conversation: [
                    ChatTurn(
                        userMessage: "Nothing terrible happened at work this week. I still spent Friday night too tired to draw.",
                        coachResponse: "If the week looked normal from the outside, what made it feel so expensive on the inside?"
                    ),
                ],
                category: .chat
            ),
            MemoryEntry(date: calendar.date(byAdding: .day, value: -47, to: .now) ?? .now, title: "Being good at a job doesn't mean it fits me.", summary: "Praise at work makes leaving harder, but competence is not the same as belonging. You can appreciate what you learned without choosing it forever.", category: .chat),
            MemoryEntry(date: calendar.date(byAdding: .day, value: -82, to: .now) ?? .now, title: "I keep waiting for a responsible time to want something else.", summary: "There may never be a moment with no rent, no health insurance, and no one to disappoint. A responsible plan can include desire instead of treating it as a problem.", category: .chat),
            MemoryEntry(date: calendar.date(byAdding: .day, value: -126, to: .now) ?? .now, title: "Drawing makes time feel like mine again.", summary: "You feel more present after an hour of drawing, even when the result is imperfect. That feeling has stayed consistent through stressful and quiet seasons.", category: .chat),
        ]
    }

    private static func makeProfile() -> ReflectionProfile {
        ReflectionProfile(
            aboutMe: "I work in operations at a software company. I'm dependable, organized, and good at a job I don't really enjoy. I draw most evenings and keep wondering whether illustration could become more than the thing I squeeze in after work.",
            lifeContext: "My salary covers rent and health insurance, and lets me save a little. Nothing is urgently wrong, which makes leaving feel irresponsible—but staying has started to feel like choosing this life by default.",
            values: ["Creative expression", "Stability", "Independence", "Time for people I love"],
            currentFocus: ["Figure out whether I want an illustration career or just relief from my job", "Build enough financial room to make a choice without panic"],
            goals: ["Make illustration a meaningful part of my working life", "Have work that leaves energy for the rest of my life"],
            desiredChanges: ["Stop treating exhaustion as the price of being responsible", "Test what I want before making a permanent decision"],
            patterns: [
                "I minimize how unhappy I am because the job looks good on paper.",
                "I imagine quitting when I'm exhausted, then talk myself out of changing anything once I recover.",
            ],
            strengths: [
                "Reliable and thoughtful under pressure",
                "Patient attention to detail",
                "A visual style people recognize as mine",
            ],
            challenges: [
                "Rent, health insurance, and fear of unstable income",
                "Too little energy after work to test another path consistently",
            ],
            tensions: ["Creative work  ↔  Financial security", "A responsible choice  ↔  A life that feels like mine", "Relief now  ↔  A sustainable next step"]
        )
    }

    static func makeSessionSummary() -> SessionSummary {
        try! JSONDecoder().decode(SessionSummary.self, from: Data(#"""
        {
          "memory": {
            "title": "Don't ask one decision to answer two different questions",
            "summary": "You know this job is draining you. You don't yet know whether illustration should become your full-time work. Both can be true. Test the second question seriously before making the first one irreversible.",
            "keywords": {
              "person": [],
              "subject": ["career change", "illustration"],
              "event": [],
              "state": ["drained", "uncertain"],
              "pattern": ["fantasizing about quitting"],
              "value": ["creative expression", "security"]
            }
          },
          "profile_patch": {
            "current_focus_to_add": ["Test illustration as real work before deciding whether to quit"],
            "patterns_to_add": ["I imagine quitting when I'm exhausted, but avoid testing another path when I feel better"]
          },
          "actions": [
            {"title": "Finish one illustration brief with a real deadline", "due_in_days": 7},
            {"title": "Calculate the savings I would need for six months", "due_in_days": 10}
          ]
        }
        """#.utf8))
    }
}
#endif
