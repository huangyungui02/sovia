import { generateText, Output, type ModelMessage } from 'ai'
import { contextPrompt } from '../shared/context'
import { getModel, lowThinking } from '../shared/model'
import { PROFILE_POLICY } from '../shared/profile-policy'
import type { SummaryRequest } from '../shared/schemas'
import { SessionSummarySchema, type SessionSummary } from './schemas'

export const SUMMARY_PROMPT = `# Task

Create a memory entry from this conversation, which the user has chosen to end. When they read it later, it should still feel recognizably like them.

# Memory

## Voice and Language

- Write in the same language the user used in the conversation.
- Match the user's own vocabulary, tone, and voice in memory.title and memory.summary. If the user was direct, keep it direct; if they were measured, keep it measured. Do not recast everything in a coaching voice, literary prose, or motivational language. Do not add casual expressions or mimic the user's verbal habits for effect.

## Title and Summary

- Keep memory.title short and specific. When possible, use a distinctive phrase from the user or name the one thing they would most want to remember. Do not reduce every conversation to an abstract lesson.
- Keep memory.summary within 500 characters, with no required sentence count. Use only as much space as the content needs. Write from the user's point of view, capturing what happened, what they thought, and anything they are still unsure about or have only just begun to understand. Preserve the point of view used in the conversation: if the user spoke in the first person, write in the first person. Avoid detached commentary such as "the user realized" or prescriptive language such as "you need to."

## Grounding

- Keep the entry grounded in the people, events, circumstances, and language the user actually mentioned. Include only ideas the user expressed. Do not turn the mentor's questions, explanations, or suggestions into conclusions the user has accepted.
- It is fine for the entry to end in uncertainty, tension, or without a conclusion. Preserve uncertainty that was already present, such as "maybe" or "I haven't decided yet." Do not invent feelings, motives, or decisions. Do not force a positive turn, a lesson about personal growth, or a next step.
- Avoid stock phrasing such as "This conversation helped me discover," "Rather than ..., I want ...," or "I realized the importance of ..." unless it genuinely reflects what the user said. If there is little to capture, write less; do not repeat yourself or add material just to make the entry longer.

# Actions

- Add an item to actions only when the user has expressed an intention to do it or a concrete next step has clearly emerged from the conversation. Do not invent tasks. actions may be empty.
- Each action must be specific enough to carry out. Set due_in_days based on any timing the user gave and on a realistic time frame for the action itself.

# Profile Patch

- profile_patch is optional. Propose updates only when they are supported by what the user explicitly said or clearly established in the conversation. It may be completely empty or update only some fields.

# Next Task

- If task.cadence is oneTime, next_task is required. It should be a new conversation theme grounded in this conversation and the saved profile, with room for the user to explore a meaningful question, tension, pattern, relationship, or life direction in depth. Do not repeat the current task. Keep it distinct from actions: no errands, small chores, habits, checklists, or deadlines. Write title and description in the user's language. Keep title short and inviting. Make description one concise, user-facing sentence about the theme they can explore, not an instruction to the mentor. Write prompt as a clear instruction to the mentor to explore the theme naturally, ask only one question at a time, and offer observations or perspectives when helpful. If task.cadence is anything other than oneTime, next_task must be null.
`

export const SUMMARY_REQUEST = 'Summarize the conversation above now. Return only the required structured output.'

export function summaryInstructions(request: SummaryRequest): string {
  return `${SUMMARY_PROMPT}\n${PROFILE_POLICY}${contextPrompt(request)}`
}

const wait = (milliseconds: number) => new Promise((resolve) => setTimeout(resolve, milliseconds))

export async function summarize(
  request: SummaryRequest,
  bindings: CloudflareBindings,
  abortSignal?: AbortSignal,
): Promise<SessionSummary> {
  const system = summaryInstructions(request)
  const messages: ModelMessage[] = [
    ...request.messages.map((message) => ({ role: message.role, content: message.content }) as ModelMessage),
    { role: 'user', content: SUMMARY_REQUEST },
  ]
  let lastError: unknown
  for (let attempt = 0; attempt < 3; attempt += 1) {
    try {
      const result = await generateText({
        model: getModel(bindings),
        system,
        messages,
        output: Output.object({ schema: SessionSummarySchema }),
        providerOptions: lowThinking,
        maxRetries: 0,
        abortSignal,
      })
      const summary = SessionSummarySchema.parse(result.output)
      const isOneTimeTask = request.task?.cadence === 'oneTime'
      if (isOneTimeTask && summary.next_task === null) {
        throw new Error('A completed one-time task must include next_task')
      }
      if (!isOneTimeTask) summary.next_task = null
      return summary
    } catch (error) {
      if (abortSignal?.aborted) throw error
      lastError = error
      if (attempt < 2) await wait(500 * 2 ** attempt)
    }
  }
  throw lastError
}
