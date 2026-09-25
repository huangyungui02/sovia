import { generateText, Output } from 'ai'
import { getModel, lowThinking } from '../shared/model'
import type { ReplaceTaskRequest } from '../shared/schemas'
import { NextTaskSchema } from '../summary/schemas'

export const REPLACE_TASK_PROMPT = `Create one new Sovia exploration task in the user's language.

The task is a conversation theme that the user can explore in depth with Sovia. Choose a meaningful question, tension, pattern, relationship, or life direction grounded in the supplied context. Leave room for the user's own interpretation and uncertainty. It should support a thoughtful conversation, not aim to complete a small chore.

Keep the title short and inviting. The description is one user-facing sentence explaining the theme they can explore. The prompt instructs the mentor to explore that theme naturally, ask only one question at a time, and offer observations or perspectives when helpful.

Choose a substantially different theme or angle from the current task and previous titles. Do not create an action, errand, habit, checklist, deadline, or generic self-improvement exercise. Do not invent facts about the user. If context is sparse, choose an open theme that invites the user to describe what matters to them now.`

export function replaceTaskInstructions(request: ReplaceTaskRequest): string {
  return `${REPLACE_TASK_PROMPT}\n\n# Context\n${JSON.stringify(request)}`
}

export async function generateReplacementTask(
  request: ReplaceTaskRequest,
  bindings: CloudflareBindings,
  abortSignal?: AbortSignal,
) {
  const usedTitles = new Set(
    [request.current_task.title, ...request.previous_titles].map((title) => title.trim().toLocaleLowerCase()),
  )
  for (let attempt = 0; attempt < 2; attempt += 1) {
    const result = await generateText({
      model: getModel(bindings),
      system: replaceTaskInstructions(request),
      prompt: 'Return a new exploration task with a title different from all supplied task titles.',
      output: Output.object({ schema: NextTaskSchema }),
      providerOptions: lowThinking,
      abortSignal,
    })
    const task = NextTaskSchema.parse(result.output)
    if (!usedTitles.has(task.title.toLocaleLowerCase())) return task
  }
  throw new Error('Could not generate a different task')
}
