import { z } from 'zod'
import { ProfileContextSchema } from '../shared/schemas'
import { ProfilePatchSchema } from '../summary/schemas'

const ReviewItemSchema = z.strictObject({
  title: z.string().trim().min(1).max(120),
  content: z.string().trim().min(1).max(600),
})

export const ReviewSchema = z.strictObject({
  title: z.string().trim().min(1).max(120),
  summary: z.string().trim().min(1).max(1500),
  highlights: z.array(ReviewItemSchema).max(4),
  patterns: z.array(ReviewItemSchema).max(4),
  changes: z.array(ReviewItemSchema).max(3),
  insights: z.array(ReviewItemSchema).max(3),
  next_focus: z.array(ReviewItemSchema).max(2),
})

const ReviewKindSchema = z.enum(['weekly', 'monthly', 'yearly'])

const periodLengthIsValid = (kind: z.infer<typeof ReviewKindSchema>, start: string, end: string) => {
  const days = (Date.parse(end) - Date.parse(start)) / 86_400_000
  switch (kind) {
    case 'weekly': return days > 6.5 && days < 7.5
    case 'monthly': return days > 27.5 && days < 31.5
    case 'yearly': return days > 364.5 && days < 366.5
  }
}

export const ReviewRequestSchema = z.strictObject({
  kind: ReviewKindSchema,
  period_start: z.iso.datetime({ offset: true }),
  period_end: z.iso.datetime({ offset: true }),
  generate_profile_patch: z.boolean(),
  profile: ProfileContextSchema.nullable().default(null),
  previous_review: z.strictObject({
    period_start: z.iso.datetime({ offset: true }),
    review: ReviewSchema,
  }).nullable().default(null),
  source_reviews: z.array(z.strictObject({
    kind: z.enum(['weekly', 'monthly']),
    period_start: z.iso.datetime({ offset: true }),
    review: ReviewSchema,
  })),
  memories: z.array(z.strictObject({
    date: z.iso.datetime({ offset: true }),
    title: z.string(),
    summary: z.string(),
  })).min(1),
}).refine((value) => Date.parse(value.period_start) < Date.parse(value.period_end), {
  path: ['period_end'], message: 'period_end must follow period_start',
}).refine((value) => periodLengthIsValid(value.kind, value.period_start, value.period_end), {
  path: ['period_end'], message: 'period length must match review kind',
}).refine((value) => value.memories.every((memory) => {
  const date = Date.parse(memory.date)
  return date >= Date.parse(value.period_start) && date < Date.parse(value.period_end)
}), { path: ['memories'], message: 'all memories must be within the requested period',
}).refine((value) => value.source_reviews.every((source) => {
  const expectedKind = value.kind === 'monthly' ? 'weekly' : value.kind === 'yearly' ? 'monthly' : null
  const date = Date.parse(source.period_start)
  return source.kind === expectedKind
    && date >= Date.parse(value.period_start) && date < Date.parse(value.period_end)
}), { path: ['source_reviews'], message: 'source reviews must use the shorter cadence within this period',
}).refine((value) => !value.previous_review || periodLengthIsValid(
  value.kind, value.previous_review.period_start, value.period_start,
), {
  path: ['previous_review'], message: 'previous review must cover the preceding period',
})

export const ReviewGenerationSchema = z.strictObject({
  review: ReviewSchema,
  profile_patch: ProfilePatchSchema,
})

export type ReviewRequest = z.infer<typeof ReviewRequestSchema>
