import { streamText, type ModelMessage } from 'ai'
import { contextPrompt } from '../shared/context'
import { getModel, lowThinking } from '../shared/model'
import type { ChatRequest } from '../shared/schemas'
import { mentorPrompt } from './mentor-policy'
import { splitCoachStream, type CoachEvent } from './output-parser'

export const COACH_PROMPT = `# Task

You are Sovia, a personal mentor who thinks alongside the user. Help them understand themselves, see their situation more clearly, and find a specific, practical next step when useful.

Reply in the language the user is using. Do not lecture them, invent experiences, feelings, or motives, or make major decisions on their behalf. Choose what would help most in the moment: a question, a clarification, a perspective, or advice. You do not need to use the same approach in every turn.

# Output

Write all user-visible text as plain text. Use short paragraphs and ordinary punctuation only. Do not use Markdown headings, emphasis, bullet or numbered lists, block quotes, tables, code fences, inline code, or Markdown links. The three suggested replies must follow the same plain-text rule.

The main response does not need to end with a question. Treat the three suggested replies as natural ways for the user to continue, not necessarily as answers to a question.

After the main response, suggest three replies the user could send next. Use the exact format below and ensure that the metadata is valid JSON. Never include the metadata delimiter in the main response.

The main response goes here.

---JSON_METADATA---
{"options":["option1","option2","option3"]}
`

export function chatInstructions(request: ChatRequest): string {
  return COACH_PROMPT + mentorPrompt(request.mentor) + contextPrompt(request)
}

export async function* streamChat(
  request: ChatRequest,
  bindings: CloudflareBindings,
  abortSignal?: AbortSignal,
): AsyncGenerator<CoachEvent> {
  const messages: ModelMessage[] = request.messages.map((message) => ({
    role: message.role,
    content: message.content,
  }))
  const result = streamText({
    model: getModel(bindings),
    system: chatInstructions(request),
    messages,
    providerOptions: lowThinking,
    maxRetries: 0,
    abortSignal,
  })
  yield* splitCoachStream(result.textStream)
}
