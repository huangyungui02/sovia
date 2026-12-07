import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SoviaJSONDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]

    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct DataImportPreview: Equatable {
    let memories: Int
    let actions: Int
    let hasProfile: Bool
    let weeklyReviews: Int
    let monthlyReviews: Int
    let yearlyReviews: Int
}

struct DataImportReport: Equatable {
    let added: Int
    let updated: Int
    let ignored: Int
}

struct PendingDataImport: Identifiable {
    let id = UUID()
    let data: Data
    let preview: DataImportPreview
}

enum SoviaDataTransfer {
    static let format = "sovia"
    static let currentVersion = 1
    static let maximumImportSize = 50 * 1_024 * 1_024

    @MainActor
    static func exportData(from context: ModelContext, now: Date = .now) throws -> Data {
        let memories = try context.fetch(FetchDescriptor<MemoryEntry>())
            .filter { $0.category != .onboarding }
        let exportedMemoryIDs = Set(memories.map(\.id))

        let archive = SoviaDataArchive(
            format: format,
            version: currentVersion,
            exportedAt: now,
            profile: try context.fetch(FetchDescriptor<ReflectionProfile>()).first.map(ProfileRecord.init),
            memories: memories.map(MemoryRecord.init),
            reviews: try context.fetch(FetchDescriptor<Review>()).map { try ReviewArchiveRecord(review: $0) },
            actions: try context.fetch(FetchDescriptor<ActionItem>()).map { ActionRecord(
                action: $0,
                memoryID: $0.memoryID.flatMap { exportedMemoryIDs.contains($0) ? $0 : nil }
            ) }
        )

        return try encoder.encode(archive)
    }

    static func preview(data: Data) throws -> DataImportPreview {
        let archive = try decodeAndValidate(data)
        return DataImportPreview(
            memories: archive.memories.filter { $0.category != .onboarding }.count,
            actions: archive.actions.count,
            hasProfile: archive.profile != nil,
            weeklyReviews: archive.reviews?.filter { $0.kind == .weekly }.count ?? 0,
            monthlyReviews: archive.reviews?.filter { $0.kind == .monthly }.count ?? 0,
            yearlyReviews: archive.reviews?.filter { $0.kind == .yearly }.count ?? 0
        )
    }

    @MainActor
    static func importData(_ data: Data, into context: ModelContext) throws -> DataImportReport {
        let archive = try decodeAndValidate(data)
        var added = 0
        var updated = 0
        var ignored = 0

        do {
            if let record = archive.profile {
                if let profile = try context.fetch(FetchDescriptor<ReflectionProfile>()).first {
                    record.apply(to: profile)
                    updated += 1
                } else {
                    context.insert(record.makeModel())
                    added += 1
                }
            }

            let existingMemories = try modelsByID(context.fetch(FetchDescriptor<MemoryEntry>()), id: \.id)
            for record in archive.memories {
                guard record.category != .onboarding else {
                    ignored += 1
                    continue
                }
                if let memory = existingMemories[record.id] {
                    try record.apply(to: memory)
                    updated += 1
                } else {
                    context.insert(try record.makeModel())
                    added += 1
                }
            }

            let availableMemoryIDs = Set(try context.fetch(FetchDescriptor<MemoryEntry>())
                .filter { $0.category != .onboarding }
                .map(\.id))
            let localReviews = try context.fetch(FetchDescriptor<Review>())
            let existingReviews = try modelsByID(localReviews, id: \.id)
            for record in archive.reviews ?? [] {
                if let review = existingReviews[record.id] ?? localReviews.first(where: {
                    $0.kind == record.kind && $0.periodStart == record.periodStart
                }) {
                    try record.apply(to: review)
                    updated += 1
                } else {
                    context.insert(try record.makeModel())
                    added += 1
                }
            }
            let existingActions = try modelsByID(context.fetch(FetchDescriptor<ActionItem>()), id: \.id)
            for record in archive.actions {
                let memoryID = record.memoryId.flatMap { availableMemoryIDs.contains($0) ? $0 : nil }
                if let action = existingActions[record.id] {
                    record.apply(to: action, memoryID: memoryID)
                    updated += 1
                } else {
                    context.insert(record.makeModel(memoryID: memoryID))
                    added += 1
                }
            }

            try context.save()
            return DataImportReport(added: added, updated: updated, ignored: ignored)
        } catch {
            context.rollback()
            throw error
        }
    }

    private static func decodeAndValidate(_ data: Data) throws -> SoviaDataArchive {
        guard data.count <= maximumImportSize else { throw DataTransferError.fileTooLarge }
        let archive: SoviaDataArchive
        do {
            archive = try decoder.decode(SoviaDataArchive.self, from: data)
        } catch {
            throw DataTransferError.invalidFile
        }
        guard archive.format == format else { throw DataTransferError.invalidFile }
        guard archive.version == currentVersion else {
            throw DataTransferError.unsupportedVersion(archive.version)
        }
        try requireUnique(archive.memories.map(\.id))
        let reviews = archive.reviews ?? []
        try requireUnique(reviews.map(\.id))
        guard Set(reviews.map { "\($0.kind.rawValue):\($0.periodStart.timeIntervalSince1970)" }).count == reviews.count else {
            throw DataTransferError.invalidFile
        }
        try requireUnique(archive.actions.map(\.id))
        guard archive.actions.allSatisfy({ !($0.isComplete && $0.isCancelled) }) else {
            throw DataTransferError.invalidFile
        }
        return archive
    }

    private static func requireUnique(_ ids: [UUID]) throws {
        guard Set(ids).count == ids.count else { throw DataTransferError.duplicateIdentifiers }
    }

    private static func modelsByID<Model>(_ models: [Model], id: KeyPath<Model, UUID>) throws -> [UUID: Model] {
        var result: [UUID: Model] = [:]
        for model in models {
            let identifier = model[keyPath: id]
            guard result[identifier] == nil else { throw DataTransferError.duplicateLocalIdentifiers }
            result[identifier] = model
        }
        return result
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }
}

private struct SoviaDataArchive: Codable {
    let format: String
    let version: Int
    let exportedAt: Date
    let profile: ProfileRecord?
    let memories: [MemoryRecord]
    let reviews: [ReviewArchiveRecord]?
    let actions: [ActionRecord]
}

private struct ReviewArchiveRecord: Codable {
    let id: UUID
    let kind: ReviewKind
    let periodStart: Date
    let createdAt: Date
    let content: ReviewContent

    init(review: Review) throws {
        guard let content = review.content else { throw DataTransferError.invalidFile }
        id = review.id
        kind = review.kind
        periodStart = review.periodStart
        createdAt = review.createdAt
        self.content = content
    }

    func makeModel() throws -> Review {
        try Review(id: id, kind: kind, periodStart: periodStart, createdAt: createdAt, content: content)
    }

    func apply(to review: Review) throws {
        review.kindRawValue = kind.rawValue
        review.periodStart = periodStart
        review.createdAt = createdAt
        review.contentData = try JSONEncoder().encode(content)
    }
}

private struct ProfileRecord: Codable {
    let aboutMe: String
    let lifeContext: String
    let values: [String]
    let currentFocus: [String]
    let goals: [String]
    let desiredChanges: [String]
    let tensions: [String]
    let patterns: [String]
    let strengths: [String]
    let challenges: [String]

    init(profile: ReflectionProfile) {
        aboutMe = profile.aboutMe
        lifeContext = profile.lifeContext
        values = profile.values
        currentFocus = profile.currentFocus
        goals = profile.goals
        desiredChanges = profile.desiredChanges
        tensions = profile.tensions
        patterns = profile.patterns
        strengths = profile.strengths
        challenges = profile.challenges
    }

    func makeModel() -> ReflectionProfile {
        ReflectionProfile(
            aboutMe: aboutMe,
            lifeContext: lifeContext,
            values: values,
            currentFocus: currentFocus,
            goals: goals,
            desiredChanges: desiredChanges,
            patterns: patterns,
            strengths: strengths,
            challenges: challenges,
            tensions: tensions
        )
    }

    func apply(to profile: ReflectionProfile) {
        profile.aboutMe = aboutMe
        profile.lifeContext = lifeContext
        profile.values = values
        profile.currentFocus = currentFocus
        profile.goals = goals
        profile.desiredChanges = desiredChanges
        profile.tensions = tensions
        profile.patterns = patterns
        profile.strengths = strengths
        profile.challenges = challenges
    }
}

private struct MemoryRecord: Codable {
    let id: UUID
    let date: Date
    let title: String
    let summary: String
    let conversation: [ChatTurn]
    let category: MemoryCategory

    init(memory: MemoryEntry) {
        id = memory.id
        date = memory.date
        title = memory.title
        summary = memory.summary
        conversation = memory.conversation
        category = memory.category
    }

    func makeModel() throws -> MemoryEntry {
        MemoryEntry(
            id: id,
            date: date,
            title: title,
            summary: summary,
            conversation: conversation,
            category: category
        )
    }

    func apply(to memory: MemoryEntry) throws {
        memory.date = date
        memory.title = title
        memory.summary = summary
        memory.conversationData = try JSONEncoder().encode(conversation)
        memory.categoryRawValue = category.rawValue
    }
}

private struct ActionRecord: Codable {
    let id: UUID
    let title: String
    let dueDate: Date
    let isComplete: Bool
    let isCancelled: Bool
    let cancellationReason: String
    let completedAt: Date?
    let abandonedAt: Date?
    let createdAt: Date
    let memoryId: UUID?

    init(action: ActionItem, memoryID: UUID?) {
        id = action.id
        title = action.title
        dueDate = action.dueDate
        isComplete = action.isComplete
        isCancelled = action.isCancelled
        cancellationReason = action.cancellationReason
        completedAt = action.completedAt
        abandonedAt = action.abandonedAt
        createdAt = action.createdAt
        memoryId = memoryID
    }

    func makeModel(memoryID: UUID?) -> ActionItem {
        ActionItem(
            id: id,
            title: title,
            dueDate: dueDate,
            isComplete: isComplete,
            isAbandoned: isCancelled,
            cancellationReason: cancellationReason,
            completedAt: completedAt,
            abandonedAt: abandonedAt,
            createdAt: createdAt,
            memoryID: memoryID
        )
    }

    func apply(to action: ActionItem, memoryID: UUID?) {
        action.title = title
        action.dueDate = dueDate
        action.isComplete = isComplete
        action.isCancelled = isCancelled
        action.cancellationReason = cancellationReason
        action.completedAt = completedAt
        action.abandonedAt = abandonedAt
        action.createdAt = createdAt
        action.memoryID = memoryID
    }
}

enum DataTransferError: LocalizedError {
    case invalidFile
    case unsupportedVersion(Int)
    case fileTooLarge
    case duplicateIdentifiers
    case duplicateLocalIdentifiers

    var errorDescription: String? {
        switch self {
        case .invalidFile:
            String(localized: "This isn't a valid Sovia data file.")
        case .unsupportedVersion(let version):
            String(localized: "This Sovia data file uses unsupported version \(version).")
        case .fileTooLarge:
            String(localized: "This data file is too large to import.")
        case .duplicateIdentifiers:
            String(localized: "This data file contains duplicate records.")
        case .duplicateLocalIdentifiers:
            String(localized: "Existing data contains duplicate records and couldn't be updated safely.")
        }
    }
}
