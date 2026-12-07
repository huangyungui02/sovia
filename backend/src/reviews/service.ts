import { generateText, Output } from 'ai'
import { getModel, lowThinking } from '../shared/model'
import { PROFILE_FIELDS } from '../shared/schemas'
import { ProfilePatchSchema } from '../summary/schemas'
import { ReviewGenerationSchema, ReviewSchema, type ReviewRequest } from './schemas'

export const REVIEW_PROMPT = `Create a personal review for the requested period. The current profile is background, the previous review provides continuity, and shorter source reviews may help connect events. Use this period's dated memories as the primary evidence. Do not present older events, saved profile statements, or speculative source-review insights as new events in this period. A memory summary may contain a mentor's suggestion; do not treat that as the user's decision. Write in the language used in the memories, with the user's natural tone.

Return exactly seven fields. Title: a specific theme without a date. Summary: the period's main thread and overall direction, not a list or repetition of highlights. Highlights: up to four important events, thoughts, decisions, achievements, or turning points. Patterns: repeated emotional or behavioral associations supported by at least two distinct memory entries; a single event is not a pattern. Changes: one to three before-to-after shifts supported by chronology; return [] if unclear. Insights: one to three deeper understandings grounded in the records; use tentative wording such as "may", "seems", or "might" when interpreting what the user did not explicitly say. Never diagnose or assert hidden motives. Next focus: one or two meaningful directions to notice or explore, not tasks, targets, deadlines, or a checklist.

Each array item has a short title and one or two sentences of content. Empty arrays are preferable to invented material. Do not add mood scores, productivity, achievements, challenges, or gratitude fields.`

const CADENCE_GUIDANCE: Record<ReviewRequest['kind'], string> = {
  weekly: 'Summarize this week compared with its beginning. Keep the title to about 4–10 English words or a similarly short phrase. Aim for an 80–150 word English summary when there is enough evidence, and be shorter when there is not. Next focus points toward the coming week.',
  monthly: 'Summarize this month compared with its beginning. Emphasize important experiences and shifts in priorities, state, self-understanding, or direction. Patterns must recur across weeks. Next focus points toward the coming month.',
  yearly: 'Summarize this year compared with its beginning and where it ultimately brought the user. Emphasize major experiences and turning points, enduring patterns, and changes in values, relationships, goals, self-understanding, or life direction. Next focus points toward the coming year or next life stage.',
}

export const REVIEW_PROFILE_PROMPT = `Update the user's lasting profile after reading this period's memories and completed review. The review helps connect events, but its insights are tentative interpretations, not facts the user has endorsed. Source and previous reviews provide context, not independent proof of a new profile fact.

Only save durable facts, commitments, ongoing concerns, or settled self-understandings explicitly supported by this period's memory entries. Do not copy highlights, next_focus, temporary emotions, or speculative insights into the profile. A pattern belongs in the profile only if the user has recognized it as recurring, not merely because the review inferred it. Prefer no update when evidence is thin.

Profile fields:
${Object.entries(PROFILE_FIELDS).map(([key, meaning]) => `- ${key}: ${meaning}`).join('\n')}

Return a profile patch. Use null for unchanged text fields and [] for unchanged lists. Preserve existing about_me and life_context unless a current memory explicitly revises them; any non-null text must be the complete revised text. Add only genuinely new ideas and avoid duplicates. Remove an existing list entry only when this period's memories clearly say it no longer applies, using its exact saved text. Write additions in the user's language. Never turn a possible next focus into a goal or action.`

export async function generateReview(
  request: ReviewRequest,
  bindings: CloudflareBindings,
  abortSignal?: AbortSignal,
) {
  const model = getModel(bindings)
  const reviewResult = await generateText({
    model,
    system: `${REVIEW_PROMPT}\n\n${CADENCE_GUIDANCE[request.kind]}`,
    prompt: JSON.stringify(request),
    output: Output.object({ schema: ReviewSchema }),
    providerOptions: lowThinking,
    abortSignal,
  })
  const review = reviewResult.output
  if (!request.generate_profile_patch) {
    return ReviewGenerationSchema.parse({ review, profile_patch: {} })
  }
  const profileResult = await generateText({
    model,
    system: REVIEW_PROFILE_PROMPT,
    prompt: JSON.stringify({ ...request, review }),
    output: Output.object({ schema: ProfilePatchSchema }),
    providerOptions: lowThinking,
    abortSignal,
  })
  return ReviewGenerationSchema.parse({ review, profile_patch: profileResult.output })
}
