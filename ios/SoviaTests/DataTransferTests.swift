import Foundation
import SwiftData
import Testing
@testable import Sovia

struct DataTransferTests {
    @MainActor @Test func exportIncludesOnlyCoreNonOnboardingData() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let tasks = SoviaTask.onboardingTasks(on: now)
        tasks.forEach(context.insert)
        context.insert(MemoryEntry(
            date: now,
            title: "Onboarding",
            summary: "Excluded",
            category: .onboarding,
            soviaTaskID: tasks[0].id
        ))
        let memory = MemoryEntry(
            date: now,
            title: "A useful insight",
            summary: "Included",
            conversation: [ChatTurn(userMessage: "Hello", coachResponse: "Hi")],
            category: .chat
        )
        context.insert(memory)
        context.insert(try Review(kind: .weekly, periodStart: now, content: ReviewContent(
            title: "A week of choices", summary: "I kept weighing what to do next.",
            highlights: [ReviewItem(title: "A decision", content: "I decided to wait.")],
            patterns: [], changes: [], insights: [], nextFocus: []
        )))
        context.insert(try Review(kind: .monthly, periodStart: now, content: ReviewContent(
            title: "A month of decisions", summary: "I found a direction.",
            highlights: [], patterns: [], changes: [], insights: [], nextFocus: []
        )))
        context.insert(ActionItem(title: "Take a walk", dueDate: now, memoryID: memory.id))
        context.insert(ReflectionProfile(aboutMe: "A designer"))
        try context.save()

        let data = try SoviaDataTransfer.exportData(from: context, now: now)
        let payload = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let memories = try #require(payload["memories"] as? [[String: Any]])
        let reviews = try #require(payload["reviews"] as? [[String: Any]])

        #expect(payload["format"] as? String == "sovia")
        #expect(payload["version"] as? Int == 1)
        #expect(memories.count == 1)
        #expect(reviews.count == 2)
        #expect(reviews.contains { $0["kind"] as? String == "monthly" })
        #expect(reviews.contains { $0["kind"] as? String == "weekly"
            && ($0["content"] as? [String: Any])?["title"] as? String == "A week of choices" })
        #expect(memories[0]["title"] as? String == "A useful insight")
        #expect(memories[0]["keywords"] == nil)
        #expect(payload["tasks"] == nil)
        #expect(memories[0]["sovia_task_id"] == nil)
        #expect(payload["mentor_preferences"] == nil)
        #expect(payload["appearance"] == nil)
    }

    @MainActor @Test func repeatedImportOverwritesMatchingRecordsWithoutDuplicatingThem() throws {
        let source = try makeContainer()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let memoryID = UUID()
        let actionID = UUID()
        let sourceTaskID = UUID()
        let localTaskID = UUID()
        source.mainContext.insert(ReflectionProfile(
            aboutMe: "Updated profile",
            values: [],
            goals: ["Ship Sovia"]
        ))
        source.mainContext.insert(MemoryEntry(
            id: memoryID,
            date: now,
            title: "Updated memory",
            summary: "Updated summary",
            category: .chat,
            soviaTaskID: sourceTaskID
        ))
        source.mainContext.insert(ActionItem(
            id: actionID,
            title: "Updated action",
            dueDate: now,
            memoryID: memoryID
        ))
        source.mainContext.insert(try Review(kind: .weekly, periodStart: now, content: ReviewContent(
            title: "Finding a direction", summary: "I thought about a change.",
            highlights: [], patterns: [], changes: [], insights: [], nextFocus: []
        )))
        source.mainContext.insert(try Review(kind: .yearly, periodStart: now, content: ReviewContent(
            title: "A year of decisions", summary: "I made room for change.",
            highlights: [], patterns: [], changes: [], insights: [], nextFocus: []
        )))
        source.mainContext.insert(SoviaTask(
            id: sourceTaskID,
            title: "Updated task",
            prompt: "Reflect",
            cadence: .oneTime
        ))
        try source.mainContext.save()
        let data = try SoviaDataTransfer.exportData(from: source.mainContext, now: now)

        let destination = try makeContainer()
        destination.mainContext.insert(ReflectionProfile(
            aboutMe: "Old profile",
            values: ["Should be cleared"]
        ))
        destination.mainContext.insert(MemoryEntry(
            id: memoryID,
            date: now.addingTimeInterval(-1_000),
            title: "Old memory",
            summary: "Old summary",
            category: .chat,
            soviaTaskID: localTaskID
        ))
        destination.mainContext.insert(ActionItem(
            id: actionID,
            title: "Old action",
            dueDate: now.addingTimeInterval(-86_400)
        ))
        destination.mainContext.insert(SoviaTask(
            id: localTaskID,
            title: "Old task",
            prompt: "Old prompt",
            cadence: .oneTime
        ))
        try destination.mainContext.save()

        let firstReport = try SoviaDataTransfer.importData(data, into: destination.mainContext)
        let secondReport = try SoviaDataTransfer.importData(data, into: destination.mainContext)

        #expect(firstReport == DataImportReport(added: 2, updated: 3, ignored: 0))
        #expect(secondReport == DataImportReport(added: 0, updated: 5, ignored: 0))
        let profiles = try destination.mainContext.fetch(FetchDescriptor<ReflectionProfile>())
        let memories = try destination.mainContext.fetch(FetchDescriptor<MemoryEntry>())
        let actions = try destination.mainContext.fetch(FetchDescriptor<ActionItem>())
        let tasks = try destination.mainContext.fetch(FetchDescriptor<SoviaTask>())
        let reviews = try destination.mainContext.fetch(FetchDescriptor<Review>())
        #expect(profiles.count == 1)
        #expect(profiles[0].aboutMe == "Updated profile")
        #expect(profiles[0].values.isEmpty)
        #expect(profiles[0].goals == ["Ship Sovia"])
        #expect(memories.count == 1 && memories[0].title == "Updated memory")
        #expect(memories[0].soviaTaskID == localTaskID)
        #expect(actions.count == 1 && actions[0].title == "Updated action")
        #expect(actions[0].memoryID == memoryID)
        #expect(tasks.count == 1 && tasks[0].title == "Old task")
        #expect(reviews.count == 2)
        #expect(reviews.contains { $0.kind == .weekly && $0.content?.title == "Finding a direction" })
        #expect(reviews.contains { $0.kind == .yearly && $0.content?.title == "A year of decisions" })
    }

    @MainActor @Test func importRejectsMalformedAndDuplicateData() throws {
        let container = try makeContainer()
        #expect(throws: DataTransferError.self) {
            _ = try SoviaDataTransfer.preview(data: Data("not json".utf8))
        }

        let id = UUID().uuidString
        let duplicateJSON = """
        {
          "format": "sovia",
          "version": 1,
          "exported_at": "2027-01-15T08:00:00Z",
          "profile": null,
          "memories": [
            {"id":"\(id)","date":"2027-01-15T08:00:00Z","title":"One","summary":"S","conversation":[],"category":"chat"},
            {"id":"\(id)","date":"2027-01-15T08:00:00Z","title":"Two","summary":"S","conversation":[],"category":"chat"}
          ],
          "actions": [],
          "tasks": [
            {"id":"\(UUID())","title":"Ignored","prompt":"P","cadence":"oneTime","start_date":"2027-01-15T08:00:00Z","created_at":"2027-01-15T08:00:00Z"}
          ]
        }
        """
        #expect(throws: DataTransferError.self) {
            _ = try SoviaDataTransfer.importData(Data(duplicateJSON.utf8), into: container.mainContext)
        }
    }

    @MainActor
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema([ActionItem.self, MemoryEntry.self, Review.self,
                             ReflectionProfile.self, SoviaTask.self])
        return try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
        )
    }
}
