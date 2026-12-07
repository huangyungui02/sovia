import { beforeEach, describe, expect, it, vi } from 'vitest'
import { generateText } from 'ai'
import { generateReview } from '../src/reviews/service'
import { ReviewRequestSchema } from '../src/reviews/schemas'

vi.mock('ai', () => ({
  generateText: vi.fn(),
  Output: { object: vi.fn(() => ({})) },
}))
vi.mock('../src/shared/model', () => ({
  getModel: vi.fn(() => ({})),
  lowThinking: {},
}))

const review = {
  title: 'A period of reflection', summary: 'I thought about change.',
  highlights: [], patterns: [], changes: [], insights: [], next_focus: [],
}

const periods = [
  { kind: 'weekly', period_start: '2026-09-21T00:00:00+08:00', period_end: '2026-09-28T00:00:00+08:00' },
  { kind: 'monthly', period_start: '2026-09-01T00:00:00+08:00', period_end: '2026-10-01T00:00:00+08:00' },
  { kind: 'yearly', period_start: '2026-01-01T00:00:00+08:00', period_end: '2027-01-01T00:00:00+08:00' },
] as const

describe('review profile generation', () => {
  beforeEach(() => vi.mocked(generateText).mockReset())

  for (const period of periods) {
    it(`skips profile generation for a past ${period.kind} review`, async () => {
      vi.mocked(generateText).mockResolvedValueOnce({ output: review } as never)
      const request = ReviewRequestSchema.parse({
        ...period, generate_profile_patch: false, profile: null,
        previous_review: null, source_reviews: [],
        memories: [{ date: period.period_start, title: 'A thought', summary: 'I reflected.' }],
      })

      const result = await generateReview(request, {} as CloudflareBindings)

      expect(generateText).toHaveBeenCalledTimes(1)
      expect(result.profile_patch.current_focus_to_add).toEqual([])
    })
  }

  it('generates a profile patch when requested', async () => {
    vi.mocked(generateText)
      .mockResolvedValueOnce({ output: review } as never)
      .mockResolvedValueOnce({ output: { current_focus_to_add: ['Explore a change'] } } as never)
    const period = periods[0]
    const request = ReviewRequestSchema.parse({
      ...period, generate_profile_patch: true, profile: null,
      previous_review: null, source_reviews: [],
      memories: [{ date: period.period_start, title: 'A thought', summary: 'I reflected.' }],
    })

    const result = await generateReview(request, {} as CloudflareBindings)

    expect(generateText).toHaveBeenCalledTimes(2)
    expect(result.profile_patch.current_focus_to_add).toEqual(['Explore a change'])
  })
})
