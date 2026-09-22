import type { ChatRequest, SummaryRequest } from './schemas'

export function contextPrompt(request: ChatRequest | SummaryRequest): string {
  const sections: string[] = []

  if (request.task) {
    sections.push(`# Current Task

The user is currently working through the following Sovia task. Guide the conversation naturally toward its goal, and do not repeat the task instructions verbatim:

${JSON.stringify(request.task)}`)
  }

  if (request.daily_reflection) {
    sections.push(`# Current Daily Reflection

This is the user's recurring Daily Reflection. The device provides two timestamps: previous_completed_at is when the last Daily Reflection was completed and saved, and started_at is when this one began. If previous_completed_at is null, this is the user's first Daily Reflection. Explore what happened during this period, what the user did, and how they have been doing. Ask one question at a time, and do not turn the Daily Reflection into an interrogation or a compliance exercise:

${JSON.stringify(request.daily_reflection)}`)
  }

  const userContext: string[] = []
  if (request.profile) {
    userContext.push(`## User Profile

The user's current saved profile appears below. Draw on it only when it is relevant. If it conflicts with what the user says in this conversation, treat the user's current account as authoritative:

${JSON.stringify(request.profile)}`)
  }

  if (request.actions.length > 0) {
    let description: string
    if (request.daily_reflection) {
      description = 'Relevant actions are listed below. They include up to three active actions with the nearest due dates when this Daily Reflection began. They also include up to three completed, paused, and abandoned actions in each category, ordered from most to least recent, from the period between the last completed Daily Reflection and the start of this one. For a first Daily Reflection, the same limits apply across the user\'s full history.'
    } else {
      description = "Relevant actions are listed below. They include up to three active actions with the nearest due dates, along with actions completed, paused, or abandoned today in the user's local time zone."
    }
    userContext.push(`## User Actions

${description}

Here, paused means that the due date has passed; it does not mean the user chose to give up. Mention these actions only when they are relevant to the conversation. Do not pressure the user, draw conclusions about their character from an action's status, or suggest an action that is already saved:

${JSON.stringify(request.actions)}`)
  }

  if (request.memories.length > 0) {
    let description = ''
    if (request.daily_reflection) {
      description = 'The summaries below come from the period between the last completed Daily Reflection, including memories saved at that time, and the start of this one. For a first Daily Reflection, they may come from the user\'s full history. No more than five are included, ordered from most to least recent.\n\n'
    }
    userContext.push(`## User Memory

${description}Below are up to five recent conversation summaries; the original conversations are not included. Use them only as background. They are not new evidence from the current conversation, so do not present them as fresh discoveries or use them to propose the same profile update again:

${JSON.stringify(request.memories)}`)
  }

  if (userContext.length > 0) sections.push(`# User Context\n\n${userContext.join('\n\n')}`)
  return sections.length > 0 ? `\n\n${sections.join('\n\n')}` : ''
}
