import { describe, expect, it } from 'vitest'
import { app } from '../src/index'
import { splitCoachStream } from '../src/chat/output-parser'
import { chatInstructions } from '../src/chat/service'
import { ChatRequestSchema, MentorConfigSchema, ReplaceTaskRequestSchema, SummaryRequestSchema, TaskContextSchema } from '../src/shared/schemas'
import { summaryInstructions } from '../src/summary/service'
import { MemoryDraftSchema, NextTaskSchema, SuggestedActionSchema } from '../src/summary/schemas'
import { replaceTaskInstructions } from '../src/tasks/service'
import { ReviewGenerationSchema, ReviewRequestSchema, ReviewSchema } from '../src/reviews/schemas'
import { REVIEW_PROFILE_PROMPT, REVIEW_PROMPT } from '../src/reviews/service'

const messages = (...contents: string[]) => contents.map((content, index) => ({
  role: index % 2 === 0 ? 'user' as const : 'assistant' as const,
  content,
}))

const payload = (conversation: ReturnType<typeof messages>, overrides: Record<string, unknown> = {}) => ({
  messages: conversation,
  mentor: {},
  actions: [],
  memories: [],
  ...overrides,
})

describe('wire contracts', () => {
  it('accepts weekly context and keeps review and profile patch contracts separate', () => {
    const review = {
      title: 'A quieter week', summary: 'I was tired.', highlights: [], patterns: [],
      changes: [], insights: [], next_focus: [],
    }
    const request = {
      kind: 'weekly', period_start: '2026-09-14T00:00:00+08:00',
      period_end: '2026-09-21T00:00:00+08:00',
      generate_profile_patch: false,
      profile: { about_me: 'An illustrator', current_focus: ['A career change'] },
      previous_review: { period_start: '2026-09-07T00:00:00+08:00', review },
      source_reviews: [],
      memories: [{ date: '2026-09-15T12:00:00+08:00', title: 'An ordinary day', summary: 'I felt tired.' }],
    }
    const parsed = ReviewRequestSchema.parse(request)
    expect(parsed.memories).toHaveLength(1)
    expect(parsed.generate_profile_patch).toBe(false)
    expect(() => ReviewRequestSchema.parse({ ...request, generate_profile_patch: 'false' })).toThrow()
    expect(parsed.profile?.about_me).toBe('An illustrator')
    expect(parsed.previous_review?.review.title).toBe('A quieter week')
    expect(() => ReviewRequestSchema.parse({ ...request, memories: [{ ...request.memories[0], date: request.period_end }] })).toThrow()
    expect(() => ReviewRequestSchema.parse({ ...request, previous_review: { ...request.previous_review, period_start: '2026-08-31T00:00:00+08:00' } })).toThrow()
    expect(() => ReviewRequestSchema.parse({ ...request, memories: [{ ...request.memories[0], user_messages: ['I felt tired.'] }] })).toThrow()
    expect(() => ReviewRequestSchema.parse({ ...request, source_reviews: [{ kind: 'weekly', period_start: request.period_start, review }] })).toThrow()
    expect(ReviewSchema.parse(review).patterns).toEqual([])
    expect(ReviewGenerationSchema.parse({ review, profile_patch: {} }).profile_patch.current_focus_to_add).toEqual([])
    expect(() => ReviewSchema.parse({ ...review, mood_score: 5 })).toThrow()
    expect(REVIEW_PROMPT).toContain('at least two distinct memory entries')
    expect(REVIEW_PROMPT).toContain('before-to-after')
    expect(REVIEW_PROFILE_PROMPT).toContain('tentative interpretations')
    expect(REVIEW_PROFILE_PROMPT).toContain('Prefer no update')
  })
  it('accepts monthly and yearly review context with the same seven content fields', () => {
    const review = {
      title: 'A year of decisions', summary: 'I made space for change.', highlights: [], patterns: [],
      changes: [], insights: [], next_focus: [],
    }
    const request = {
      kind: 'monthly', period_start: '2026-09-01T00:00:00+08:00',
      period_end: '2026-10-01T00:00:00+08:00', generate_profile_patch: true, profile: null,
      previous_review: { period_start: '2026-08-01T00:00:00+08:00', review },
      source_reviews: [{ kind: 'weekly', period_start: '2026-09-07T00:00:00+08:00', review }],
      memories: [{ date: '2026-09-15T12:00:00+08:00', title: 'A talk', summary: 'I considered a change.' }],
    }
    expect(ReviewRequestSchema.parse(request).source_reviews).toHaveLength(1)
    expect(ReviewRequestSchema.parse({
      ...request, kind: 'yearly', period_start: '2026-01-01T00:00:00+08:00',
      period_end: '2027-01-01T00:00:00+08:00', source_reviews: [{ ...request.source_reviews[0], kind: 'monthly' }],
      previous_review: { period_start: '2025-01-01T00:00:00+08:00', review },
    }).kind).toBe('yearly')
    expect(() => ReviewRequestSchema.parse({ ...request, kind: 'weekly' })).toThrow()
    expect(() => ReviewRequestSchema.parse({
      ...request, memories: [{ ...request.memories[0], date: request.period_end }],
    })).toThrow()
    expect(() => ReviewRequestSchema.parse({ ...request, source_reviews: [{ ...request.source_reviews[0], kind: 'monthly' }] })).toThrow()
    expect(() => ReviewRequestSchema.parse({ ...request, period_end: '2026-09-08T00:00:00+08:00' })).toThrow()
    expect(ReviewGenerationSchema.parse({ review, profile_patch: {} }).review).toEqual(review)
  })
  it('serves one review creation endpoint', async () => {
    const response = await app.request('/v1/reviews', {
      method: 'POST', headers: { 'content-type': 'application/json' }, body: '{}',
    })
    expect(response.status).toBe(422)
    const oldRoute = await app.request('/v1/reviews/weekly', { method: 'POST' })
    expect(oldRoute.status).toBe(404)
  })
  it('applies mentor defaults and rejects duplicate selections', () => {
    const mentor = MentorConfigSchema.parse({})
    expect(mentor.styles).toEqual(['warm', 'direct', 'candid'])
    expect(() => MentorConfigSchema.parse({ approaches: ['explore', 'explore'] })).toThrow()
  })

  it('requires complete alternating conversations and forbids extra fields', () => {
    expect(() => ChatRequestSchema.parse(payload([]))).toThrow()
    expect(() => ChatRequestSchema.parse(payload(messages('Hello', 'Answer')))).toThrow()
    expect(() => ChatRequestSchema.parse(payload([{ role: 'assistant', content: 'Answer' }]))).toThrow()
    expect(() => ChatRequestSchema.parse(payload([{ role: 'user', content: '   ' }]))).toThrow()
    expect(() => ChatRequestSchema.parse({ ...payload(messages('Hello')), unused: true })).toThrow()
    expect(() => SummaryRequestSchema.parse(payload(messages('Hello')))).toThrow()
    expect(SummaryRequestSchema.parse(payload(messages('Hello', 'Answer'))).messages).toHaveLength(2)
  })

  it('accepts only first-version task cadences', () => {
    const task = { title: 'Daily Reflection', prompt: 'Reflect on today', cadence: 'daily' }
    expect(TaskContextSchema.parse(task)).toEqual(task)
    expect(() => TaskContextSchema.parse({ ...task, cadence: 'weekly' })).toThrow()
    expect(() => TaskContextSchema.parse({ ...task, cadence: 'monthly' })).toThrow()
    expect(() => TaskContextSchema.parse({ ...task, cadence: 'yearly' })).toThrow()
  })

  it('keeps profile, memory, and mentor context in the system prompt', () => {
    const request = ChatRequestSchema.parse(payload(messages('Help me decide'), {
      mentor: { styles: ['playful'], approaches: ['advise'], lenses: ['existentialism'] },
      profile: { about_me: 'I build things', goals: ['Meaningful work'] },
      actions: [{ title: 'Decide', status: 'active', due_date: '2026-09-30' }],
      memories: [{ title: 'A past insight', summary: 'Freedom matters', date: '2026-09-17' }],
    }))
    const prompt = chatInstructions(request)
    for (const phrase of ['plain text', '300 Chinese characters', '180 words', 'not necessarily as answers to a question', 'specific, practical next step', 'natural, everyday language', 'unnecessary paraphrases', 'gently humorous', 'Existentialism', 'I build things', 'Meaningful work', 'Decide', 'Freedom matters']) {
      expect(prompt).toContain(phrase)
    }
    for (const heading of ['# User-selected mentor preferences', '## Communication styles', '## Approaches', '## Thinking lenses', '# User Context', '## User Profile', '## User Actions', '## User Memory']) {
      expect(prompt).toContain(heading)
    }
    expect(prompt).not.toContain('Personal profile field meanings')
    expect(prompt).not.toContain('## When to Update the Profile')
    expect(prompt).not.toContain('## Generating profile_patch')
  })

  it('describes chat actions the same way for new and legacy clients', () => {
    const recentAction = { title: 'Call Mei', status: 'completed', due_date: '2026-09-25', created_at: '2026-09-24T08:00:00Z' }
    const recent = ChatRequestSchema.parse(payload(messages('How should I follow up?'), { actions: [recentAction] }))
    const recentPrompt = chatInstructions(recent)
    expect(recentPrompt).toContain('Relevant actions are listed below.')
    expect(recentPrompt).toContain(recentAction.created_at)

    const legacy = ChatRequestSchema.parse(payload(messages('How should I follow up?'), {
      actions: [{ title: 'Call Mei', status: 'active', due_date: '2026-09-25' }],
    }))
    expect(chatInstructions(legacy)).toContain('Relevant actions are listed below.')
    expect(chatInstructions(legacy)).not.toContain('up to three active actions with the nearest due dates')
  })

  it('accepts all daily reflection memories and describes the supplied period', () => {
    const request = ChatRequestSchema.parse(payload(messages('How was my day?'), {
      daily_reflection: { previous_completed_at: null, started_at: '2026-09-25T12:00:00Z' },
      memories: Array.from({ length: 6 }, (_, index) => ({
        title: `Memory ${index}`,
        summary: 'A recent event',
        date: '2026-09-25T08:00:00Z',
      })),
    }))
    expect(request.memories).toHaveLength(6)
    const prompt = chatInstructions(request)
    expect(prompt).toContain('use the recent context supplied by the device')
    expect(prompt).toContain('Memory 5')
    expect(prompt).not.toContain('up to five recent conversation summaries')
  })

  it('places task guidance in its own section', () => {
    const request = ChatRequestSchema.parse(payload(messages('Help me reflect'), {
      task: { title: 'Look back', prompt: 'Reflect on a recent choice', cadence: 'oneTime' },
    }))
    const prompt = chatInstructions(request)
    expect(prompt).toContain('# Current Task\n\nThe user is currently working through')
    expect(prompt).toContain('"title":"Look back"')
  })

  it('keeps structured profile guidance in summary prompts', () => {
    const request = SummaryRequestSchema.parse(payload(messages('Help me decide', 'What matters most here?'), {
      profile: { about_me: 'I build things' },
    }))
    const prompt = summaryInstructions(request)
    for (const heading of ['# Task', '# Memory', '# Actions', '# Profile Patch', '# Next Task', '# Personal Profile', '## Field Meanings', '## When to Update the Profile', '## Generating profile_patch', '# User Context', '## User Profile']) {
      expect(prompt).toContain(heading)
    }
    expect(prompt).not.toContain('# Keywords')
    expect(prompt.match(/# Personal Profile/g)).toHaveLength(1)
    expect(prompt).toContain('Keep it distinct from actions')
  })

  it('normalizes and limits summary values', () => {
    expect(MemoryDraftSchema.parse({ title: 'A choice', summary: 'I am still deciding.' })).toEqual({ title: 'A choice', summary: 'I am still deciding.' })
    expect(() => MemoryDraftSchema.parse({ title: 'A choice', summary: 'I am still deciding.', keywords: {} })).toThrow()
    expect(() => SuggestedActionSchema.parse({ title: 'Take the next step' })).toThrow()
  })

  it('keeps the next task description separate from its mentor prompt', () => {
    const task = {
      title: 'Notice what matters',
      description: 'Explore the moments that have felt most meaningful lately.',
      prompt: 'Help the user explore recent meaningful moments. Ask one question at a time.',
    }
    expect(NextTaskSchema.parse(task)).toEqual(task)
    expect(() => NextTaskSchema.parse({ title: task.title, prompt: task.prompt })).toThrow()
    expect(() => NextTaskSchema.parse({ ...task, title: '   ' })).toThrow()
  })

  it('replaces a task with a distinct exploration theme using validated context', () => {
    const request = ReplaceTaskRequestSchema.parse({
      current_task: { title: 'Work', description: 'Explore work', prompt: 'Discuss work' },
      previous_titles: ['Values'],
      profile: { current_focus: ['Career change'] },
      memories: [{ title: 'A choice', summary: 'I want more freedom', date: '2026-09-25' }],
    })
    const instructions = replaceTaskInstructions(request)
    for (const phrase of ['conversation theme', 'not aim to complete a small chore', 'different theme', 'Career change', 'A choice', 'Values']) {
      expect(instructions).toContain(phrase)
    }
    expect(() => ReplaceTaskRequestSchema.parse({ ...request, unexpected: true })).toThrow()
  })
})

describe('chat stream parser', () => {
  it('handles a metadata marker split across chunks', async () => {
    async function* chunks() {
      yield 'A useful question\n\n---JSON_'
      yield 'METADATA---\n'
      yield '{"options":["1","2","3"]}'
    }
    const events = []
    for await (const event of splitCoachStream(chunks())) events.push(event)
    expect(events.filter((event) => event.type === 'delta').map((event) => event.delta).join('')).toBe('A useful question\n\n')
    expect(events.at(-1)).toEqual({ type: 'options', options: ['1', '2', '3'] })
  })
})

describe('Hono app', () => {
  it('serves health and returns 422 for invalid input', async () => {
    const health = await app.request('/health')
    expect(health.status).toBe(200)
    expect(await health.json()).toEqual({ status: 'ok' })

    const invalid = await app.request('/v1/chat', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(payload(messages('Hello', 'not a valid chat ending'))),
    })
    expect(invalid.status).toBe(422)
  })

  it('validates replacement requests before generating a task', async () => {
    const response = await app.request('/v1/tasks/replace', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ current_task: { title: '' } }),
    })
    expect(response.status).toBe(422)
  })
})
