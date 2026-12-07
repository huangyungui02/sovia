import SwiftData
import SwiftUI

private enum HomeSession: Hashable {
    case task(UUID)
    case freeform(String)
}

private enum HomePendingAction: Hashable {
    case task(UUID)
    case replace(UUID)
    case input(SessionInputMode)
    case freeform(String)
}

private struct GeneratedReview: Identifiable {
    let period: ReviewPeriod
    let generation: ReviewGeneration
    var id: String { period.id }
}

struct HomeView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.modelContext) private var modelContext
    @Environment(SubscriptionAccess.self) private var subscriptionAccess
    @Query(sort: \MemoryEntry.date, order: .reverse) private var memories: [MemoryEntry]
    @Query(sort: \SoviaTask.createdAt) private var tasks: [SoviaTask]
    @Query(sort: \ActionItem.createdAt) private var actions: [ActionItem]
    @Query(sort: \Review.periodStart, order: .reverse) private var reviews: [Review]
    @Query private var profiles: [ReflectionProfile]
    @State private var submittedPrompt = ""
    @State private var selectedSession: HomeSession?
    @State private var inputMode: SessionInputMode?
    @State private var selectedDate = Calendar.current.startOfDay(for: Date.now)
    @State private var showsMentorSettings = false
    @State private var pendingAction: HomePendingAction?
    @State private var replacingTaskID: UUID?
    @State private var rejectedTaskTitles: [UUID: [String]] = [:]
    @State private var replacementError: String?
    @State private var generatingReview: ReviewPeriod?
    @State private var generatedReview: GeneratedReview?
    @State private var reviewError: String?

    private let client = SessionClient()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            ScrollView {
                HomeCalendarView(selectedDate: $selectedDate, today: timeline.date, completedDates: activityDates)
                    .padding(.horizontal, 20)

                homeFeed(at: selectedDate, today: timeline.date)
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .onChange(of: calendar.startOfDay(for: timeline.date)) { previous, current in
                if calendar.isDate(selectedDate, inSameDayAs: previous) {
                    selectedDate = current
                }
            }
        }
        .safeAreaInset(edge: .bottom) { sessionActions }
        .navigationTitle("Sovia")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showsMentorSettings = true
                } label: {
                    Image(systemName: "camera.filters")
                }
                .accessibilityLabel("Customize Sovia")
                .accessibilityIdentifier("home.mentorSettings")
            }
        }
        .sheet(isPresented: $showsMentorSettings) {
            MentorSettingsView()
        }
        .sheet(item: $generatedReview) { generated in
            ReviewGeneratedView(generation: generated.generation, period: generated.period)
        }
        .sheet(item: $inputMode, onDismiss: {
            if !submittedPrompt.isEmpty {
                request(.freeform(submittedPrompt), isStartHere: false)
            }
        }) { mode in
            SessionInputSheet(mode: mode) { prompt in
                submittedPrompt = prompt
            }
        }
        .navigationDestination(item: $selectedSession) { destination in
            switch destination {
            case .task(let id):
                if let task = tasks.first(where: { $0.id == id }) {
                    SessionView(startingPrompt: task.sessionPrompt, soviaTask: task)
                }
            case .freeform(let prompt):
                SessionView(startingPrompt: prompt)
            }
        }
        .onChange(of: subscriptionAccess.hasPremium) { _, hasPremium in
            guard hasPremium, let pendingAction else { return }
            self.pendingAction = nil
            perform(pendingAction)
        }
        .onChange(of: subscriptionAccess.isPaywallPresented) { _, isPresented in
            if !isPresented, !subscriptionAccess.hasPremium {
                pendingAction = nil
            }
        }
        .alert("Couldn't change task", isPresented: Binding(
            get: { replacementError != nil },
            set: { if !$0 { replacementError = nil } }
        )) {
            Button("OK") { replacementError = nil }
        } message: {
            Text(replacementError ?? "")
        }
        .alert("Couldn't create review", isPresented: Binding(
            get: { reviewError != nil },
            set: { if !$0 { reviewError = nil } }
        )) {
            Button("OK", role: .cancel) { reviewError = nil }
        } message: {
            Text(reviewError ?? "")
        }
    }

    private var activityDates: [Date] {
        memories.map(\.date) + actions.compactMap(\.completedAt)
    }

    private func explorationTasks(on date: Date, today: Date) -> [SoviaTask] {
        tasks
            .filter(\.hasSupportedCadence)
            .filter { $0.occurs(on: date, today: today) }
            .filter { completionMemory(for: $0, on: date) == nil }
            .sorted { lhs, rhs in
                cadenceOrder(lhs.cadence) < cadenceOrder(rhs.cadence)
            }
    }

    private func completionMemory(for task: SoviaTask, on date: Date) -> MemoryEntry? {
        memories.first { memory in
            guard calendar.isDate(memory.date, inSameDayAs: date) else { return false }
            if memory.soviaTaskID == task.id { return true }
            return task.cadence == .daily && memory.soviaTaskID == nil
                && memory.category == .dailyReflection
        }
    }

    private func activeActions(on date: Date, today: Date) -> [ActionItem] {
        actions
            .filter { $0.isPending(on: date, asOf: today) }
            .sorted { $0.dueDate < $1.dueDate }
    }

    private func completedActions(on date: Date) -> [ActionItem] {
        actions
            .filter { $0.isComplete && calendar.isDate($0.completionDate, inSameDayAs: date) }
            .sorted { $0.completionDate > $1.completionDate }
    }

    private func memories(on date: Date) -> [MemoryEntry] {
        memories
            .filter { calendar.isDate($0.date, inSameDayAs: date) }
            .sorted { $0.date > $1.date }
    }

    private func cadenceOrder(_ cadence: TaskCadence) -> Int {
        switch cadence {
        case .oneTime: 0
        case .daily: 1
        }
    }

    private func homeFeed(at date: Date, today: Date) -> some View {
        let selectedDay = calendar.startOfDay(for: date)
        let todayStart = calendar.startOfDay(for: today)
        let isPast = selectedDay < todayStart
        let exploration = isPast ? [] : explorationTasks(on: selectedDay, today: today)
        let inProgress = isPast ? [] : activeActions(on: selectedDay, today: today)
        let completed = isPast ? completedActions(on: selectedDay) : []
        let dayMemories = memories(on: selectedDay)
        let reviewPeriods = ReviewKind.allCases.compactMap {
            ReviewPeriod.scheduled(on: selectedDay, kind: $0, calendar: calendar)
        }

        return LazyVStack(alignment: .leading, spacing: 26) {
            if !reviewPeriods.isEmpty || !exploration.isEmpty {
                HomeFeedSection(title: "Explore") {
                    ForEach(exploration, id: \.id) { task in
                        SoviaTaskCard(
                            task: task,
                            canStart: calendar.isDate(selectedDay, inSameDayAs: today),
                            showsFreeStart: task.isStartHere && !subscriptionAccess.starterIsCompleted,
                            isReplacing: replacingTaskID == task.id
                        ) {
                            request(.task(task.id), isStartHere: task.isStartHere)
                        } onReplace: {
                            request(.replace(task.id), isStartHere: false)
                        }
                    }

                    ForEach(reviewPeriods) { period in
                        if let review = savedReview(for: period), let content = review.content {
                            NavigationLink {
                                ReviewDetailView(review: review, period: period)
                            } label: {
                                HomeReviewCard(period: period, content: content, today: today,
                                               hasMemories: true, isGenerating: false, onGenerate: {})
                            }
                            .buttonStyle(.plain)
                        } else {
                            HomeReviewCard(
                                period: period,
                                content: nil,
                                today: today,
                                hasMemories: memories.contains { period.contains($0.date) },
                                isGenerating: generatingReview == period
                            ) {
                                Task { await generateReview(for: period) }
                            }
                        }
                    }
                }
            }

            if !inProgress.isEmpty {
                HomeFeedSection(title: "Active") {
                    HomeActiveActionsCard(items: inProgress, relativeTo: selectedDay)
                }
            }

            if !completed.isEmpty {
                HomeFeedSection(title: "Completed") {
                    ForEach(completed, id: \.persistentModelID) { item in
                        NavigationLink {
                            ActionDetailView(item: item)
                        } label: {
                            HomeCompletedActionCard(item: item)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !dayMemories.isEmpty {
                HomeFeedSection(title: "Memory") {
                    ForEach(dayMemories, id: \.persistentModelID) { entry in
                        NavigationLink {
                            MemoryDetailView(entry: entry)
                        } label: {
                            HomeMemoryCard(entry: entry)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var sessionActions: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 12) {
                Button {
                    submittedPrompt = ""
                    request(.input(.speak), isStartHere: false)
                } label: {
                    actionLabel("Speak", icon: "mic")
                }
                .buttonStyle(.glass)

                Button {
                    submittedPrompt = ""
                    request(.input(.write), isStartHere: false)
                } label: {
                    actionLabel("Write", icon: "square.and.pencil")
                }
                .buttonStyle(.glass)
            }
            .buttonBorderShape(.capsule)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 16)
    }

    private func actionLabel(_ title: LocalizedStringKey, icon: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.body.weight(.medium))
            Text(title)
                .font(.caption.weight(.medium))
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .padding(.vertical, 4)
    }

    private func request(_ action: HomePendingAction, isStartHere: Bool) {
        pendingAction = action
        Task {
            let decision = await subscriptionAccess.resolvedDecision(isStartHere: isStartHere)
            guard pendingAction == action else { return }
            switch decision {
            case .allow:
                pendingAction = nil
                perform(action)
            case .showPaywall:
                subscriptionAccess.presentPaywall()
            case .waitForSubscription:
                pendingAction = nil
            }
        }
    }

    private func perform(_ action: HomePendingAction) {
        switch action {
        case .task(let id):
            selectedSession = .task(id)
        case .replace(let id):
            Task { await replaceTask(id: id) }
        case .input(let mode):
            inputMode = mode
        case .freeform(let prompt):
            selectedSession = .freeform(prompt)
        }
    }

    @MainActor
    private func savedReview(for period: ReviewPeriod) -> Review? {
        reviews.first { $0.periodStart == period.start && $0.kind == period.kind }
    }

    @MainActor
    private func generateReview(for period: ReviewPeriod) async {
        let periodMemories = memories.filter { period.contains($0.date) }.sorted { $0.date < $1.date }
        guard generatingReview == nil, period.isDue(calendar: calendar), !periodMemories.isEmpty,
              savedReview(for: period) == nil else { return }
        generatingReview = period
        defer { generatingReview = nil }

        do {
            let previousStart = calendar.date(byAdding: period.kind.calendarComponent, value: -1,
                                              to: period.start)
            let previousReview = previousStart.flatMap { start in
                savedReview(for: ReviewPeriod(start: start, end: period.start, kind: period.kind))
            }
            let sourceKind: ReviewKind? = switch period.kind {
            case .weekly: nil
            case .monthly: .weekly
            case .yearly: .monthly
            }
            let sourceReviews = reviews.filter { $0.kind == sourceKind && period.contains($0.periodStart) }
                .sorted { $0.periodStart < $1.periodStart }
            let result = try await client.generateReview(
                for: period, memories: periodMemories, profile: profiles.first,
                previousReview: previousReview, sourceReviews: sourceReviews
            )
            guard !Task.isCancelled, savedReview(for: period) == nil else { return }
            _ = try Review.saveGenerated(result.review, for: period, in: modelContext)
            generatedReview = GeneratedReview(period: period, generation: result)
        } catch {
            reviewError = error.localizedDescription
        }
    }

    @MainActor
    private func replaceTask(id: UUID) async {
        guard replacingTaskID == nil,
              let task = tasks.first(where: { $0.id == id && $0.canReplace }) else { return }
        replacingTaskID = id
        defer { replacingTaskID = nil }

        do {
            let priorTitle = task.title
            let previousTitles = tasks.filter { $0.id != id && $0.cadence == .oneTime }.map(\.title)
                + (rejectedTaskTitles[id] ?? [])
            let replacement = try await client.replaceTask(
                task,
                profile: profiles.first.map(SessionProfileContext.init),
                memories: Array(memories.prefix(5)).map(SessionMemoryContext.init),
                previousTitles: Array(previousTitles.suffix(30))
            )
            guard !Task.isCancelled else { return }
            task.title = replacement.title
            task.userDescription = replacement.description
            task.prompt = replacement.prompt
            do {
                try modelContext.save()
                rejectedTaskTitles[id, default: []].append(priorTitle)
            } catch {
                modelContext.rollback()
                throw error
            }
        } catch {
            replacementError = error.localizedDescription
        }
    }
}

#if DEBUG
#Preview("App Store 1 · One step a day, find your way forward.") {
    NavigationStack { HomeView() }
        .environment(SubscriptionAccess.preview)
        .modelContainer(PreviewData.makeModelContainer())
}

#Preview("Daily Reflection — completed") {
    let container = PreviewData.makeModelContainer()
    let completedAt = Date.now
    container.mainContext.insert(MemoryEntry(
        date: completedAt,
        title: "I can make progress without having every answer.",
        summary: "Today's actions reminded me that a small step and an honest conversation can be more useful than waiting for certainty.",
        category: .dailyReflection
    ))
    return NavigationStack { HomeView() }
        .environment(SubscriptionAccess.preview)
        .modelContainer(container)
}
#endif
