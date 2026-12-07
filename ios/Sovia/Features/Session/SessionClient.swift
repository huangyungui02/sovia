import Foundation

struct SessionClient: Sendable {
    private let baseURL: URL
    private let session: URLSession
    private let decoder = JSONDecoder()

    init(
        baseURL: URL? = nil,
        session: URLSession = .shared
    ) {
        self.baseURL = baseURL ?? Self.configuredBaseURL()
        self.session = session
    }

    private static func configuredBaseURL() -> URL {
        if
            let value = Bundle.main.object(forInfoDictionaryKey: "SOVIA_API_BASE_URL") as? String,
            let url = URL(string: value)
        {
            return url
        }
        #if DEBUG
        return URL(string: "http://brucedemacbook-air.local:8787")!
        #else
        return URL(string: "https://api.sovia.echoversa.com")!
        #endif
    }

    func streamMessage(
        messages: [SessionConversationMessage],
        profile: SessionProfileContext?,
        mentor: SessionMentorContext,
        actions: [SessionActionContext],
        memories: [SessionMemoryContext],
        dailyReflection: SessionDailyReflectionContext? = nil,
        taskContext: SessionTaskContext? = nil
    ) -> AsyncThrowingStream<SessionStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var request = URLRequest(
                        url: baseURL
                            .appending(path: "v1")
                            .appending(path: "chat")
                    )
                    request.httpMethod = "POST"
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    request.httpBody = try JSONEncoder().encode(
                        SessionMessageRequest(
                            messages: messages,
                            profile: profile,
                            mentor: mentor,
                            actions: actions,
                            memories: memories,
                            dailyReflection: dailyReflection,
                            taskContext: taskContext
                        )
                    )

                    let (bytes, response) = try await session.bytes(for: request)
                    try Self.validate(response)
                    for try await line in bytes.lines {
                        guard !line.isEmpty else { continue }
                        let event = try decoder.decode(SessionStreamEvent.self, from: Data(line.utf8))
                        if event.type == "error" {
                            throw SessionClientError.server(
                                event.message ?? String(localized: "Sovia couldn't respond just now.")
                            )
                        }
                        continuation.yield(event)
                    }
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func endSession(
        messages: [SessionConversationMessage],
        profile: SessionProfileContext?,
        mentor: SessionMentorContext,
        actions: [SessionActionContext],
        memories: [SessionMemoryContext],
        dailyReflection: SessionDailyReflectionContext? = nil,
        taskContext: SessionTaskContext? = nil
    ) async throws -> SessionSummary {
        var request = URLRequest(
            url: baseURL
                .appending(path: "v1")
                .appending(path: "summary")
        )
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(
            SessionMessageRequest(
                messages: messages,
                profile: profile,
                mentor: mentor,
                actions: actions,
                memories: memories,
                dailyReflection: dailyReflection,
                taskContext: taskContext
            )
        )
        let (data, response) = try await session.data(for: request)
        try Self.validate(response, body: data)
        return try decoder.decode(SessionSummary.self, from: data)
    }

    func replaceTask(
        _ task: SoviaTask,
        profile: SessionProfileContext?,
        memories: [SessionMemoryContext],
        previousTitles: [String]
    ) async throws -> NextTaskDraft {
        var request = URLRequest(url: baseURL.appending(path: "v1/tasks/replace"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(ReplaceTaskRequest(
            currentTask: .init(title: task.title, description: task.displayDescription, prompt: task.prompt),
            previousTitles: previousTitles,
            profile: profile,
            memories: memories
        ))
        let (data, response) = try await session.data(for: request)
        try Self.validate(response, body: data)
        return try decoder.decode(NextTaskDraft.self, from: data)
    }

    @MainActor
    func generateReview(
        for period: ReviewPeriod,
        memories: [MemoryEntry],
        profile: ReflectionProfile?,
        previousReview: Review?,
        sourceReviews: [Review]
    ) async throws -> ReviewGeneration {
        var request = URLRequest(url: baseURL.appending(path: "v1/reviews"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(ReviewRequest(
            period: period, memories: memories, profile: profile,
            previousReview: previousReview, sourceReviews: sourceReviews
        ))
        let (data, response) = try await session.data(for: request)
        try Self.validate(response, body: data)
        return try decoder.decode(ReviewGeneration.self, from: data)
    }

    private static func validate(_ response: URLResponse, body: Data? = nil) throws {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SessionClientError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            let detail = body.flatMap { try? JSONDecoder().decode(ErrorResponse.self, from: $0).detail }
            throw SessionClientError.server(
                detail ?? String(localized: "Server returned \(httpResponse.statusCode).")
            )
        }
    }
}

struct ReplaceTaskRequest: Encodable {
    struct CurrentTask: Encodable {
        let title: String
        let description: String
        let prompt: String
    }

    let currentTask: CurrentTask
    let previousTitles: [String]
    let profile: SessionProfileContext?
    let memories: [SessionMemoryContext]

    enum CodingKeys: String, CodingKey {
        case currentTask = "current_task"
        case previousTitles = "previous_titles"
        case profile, memories
    }
}

struct SessionMessageRequest: Encodable {
    let messages: [SessionConversationMessage]
    let profile: SessionProfileContext?
    let mentor: SessionMentorContext
    let actions: [SessionActionContext]
    let memories: [SessionMemoryContext]
    let dailyReflection: SessionDailyReflectionContext?
    let taskContext: SessionTaskContext?

    init(
        messages: [SessionConversationMessage],
        profile: SessionProfileContext?,
        mentor: SessionMentorContext,
        actions: [SessionActionContext],
        memories: [SessionMemoryContext],
        dailyReflection: SessionDailyReflectionContext?,
        taskContext: SessionTaskContext? = nil
    ) {
        self.messages = messages
        self.profile = profile
        self.mentor = mentor
        self.actions = actions
        self.memories = memories
        self.dailyReflection = dailyReflection
        self.taskContext = taskContext
    }

    enum CodingKeys: String, CodingKey {
        case messages, profile, mentor, actions, memories
        case dailyReflection = "daily_reflection"
        case taskContext = "task"
    }
}

struct SessionConversationMessage: Encodable, Equatable {
    let role: String
    let content: String

    static func conversation(_ turns: [ChatTurn], appending message: String? = nil) -> [Self] {
        var result = turns.flatMap { turn in
            var messages: [Self] = []
            if let userMessage = turn.userMessage {
                messages.append(Self(role: "user", content: userMessage))
            }
            messages.append(Self(role: "assistant", content: turn.coachResponse))
            return messages
        }
        if let message {
            result.append(Self(role: "user", content: message))
        }
        return result
    }
}

private struct ErrorResponse: Decodable {
    let detail: String
}

enum SessionClientError: LocalizedError {
    case invalidResponse
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            String(localized: "The server returned an invalid response.")
        case .server(let message):
            message
        }
    }
}
