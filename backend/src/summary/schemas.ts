import { z } from 'zod'

const patchList = (description: string) => z.array(z.string()).max(5).default([]).describe(description)
const addDescription = 'New entries supported by what the user said; do not include duplicates'
const removeDescription = 'Exact text of saved entries the user corrected or that no longer apply'

export const ProfilePatchSchema = z.strictObject({
  about_me: z.string().nullable().default(null).describe('The complete revised text. Preserve anything that still applies. Use null for no change and an empty string only when the user explicitly asks to clear it.'),
  life_context: z.string().nullable().default(null).describe('The complete revised text. Preserve anything that still applies. Use null for no change and an empty string only when the user explicitly asks to clear it.'),
  current_focus_to_add: patchList(addDescription),
  current_focus_to_remove: patchList(removeDescription),
  values_to_add: patchList(addDescription),
  values_to_remove: patchList(removeDescription),
  goals_to_add: patchList(addDescription),
  goals_to_remove: patchList(removeDescription),
  desired_changes_to_add: patchList(addDescription),
  desired_changes_to_remove: patchList(removeDescription),
  tensions_to_add: patchList(addDescription),
  tensions_to_remove: patchList(removeDescription),
  patterns_to_add: patchList(addDescription),
  patterns_to_remove: patchList(removeDescription),
  strengths_to_add: patchList(addDescription),
  strengths_to_remove: patchList(removeDescription),
  challenges_to_add: patchList(addDescription),
  challenges_to_remove: patchList(removeDescription),
})

export const SuggestedActionSchema = z.strictObject({
  title: z.string().describe('A specific, achievable next step'),
  due_in_days: z.number().int().min(0).max(365).describe("The number of calendar days, in the user's local time zone, from today to a realistic deadline based on the timing they gave and the nature of the action"),
})

export const MemoryDraftSchema = z.strictObject({
  title: z.string().describe("A short, specific title in the user's own language and tone; avoid generic lessons and motivational slogans"),
  summary: z.string().max(500).describe("A personal record of no more than 500 characters, with no required sentence count. Use only as much space as the content needs. Preserve the user's voice, point of view, concrete context, and uncertainty. Include only ideas supported by what the user said, without forcing an insight, conclusion, or piece of advice."),
})

export const NextTaskSchema = z.strictObject({
  title: z.string().trim().min(1).describe('A short, inviting title for a meaningful conversation theme'),
  description: z.string().trim().min(1).describe('A concise, user-facing sentence about the theme to explore in depth'),
  prompt: z.string().trim().min(1).describe('An instruction to explore the theme with the user, ask one question at a time, and offer perspectives when helpful'),
})

export const SessionSummarySchema = z.strictObject({
  memory: MemoryDraftSchema,
  actions: z.array(SuggestedActionSchema).max(5).default([]),
  profile_patch: ProfilePatchSchema.default({
    about_me: null,
    life_context: null,
    current_focus_to_add: [],
    current_focus_to_remove: [],
    values_to_add: [],
    values_to_remove: [],
    goals_to_add: [],
    goals_to_remove: [],
    desired_changes_to_add: [],
    desired_changes_to_remove: [],
    tensions_to_add: [],
    tensions_to_remove: [],
    patterns_to_add: [],
    patterns_to_remove: [],
    strengths_to_add: [],
    strengths_to_remove: [],
    challenges_to_add: [],
    challenges_to_remove: [],
  }),
  next_task: NextTaskSchema.nullable().default(null),
})

export type SessionSummary = z.infer<typeof SessionSummarySchema>
