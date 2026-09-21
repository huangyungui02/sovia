import type { MentorConfig } from '../shared/schemas'

const STYLE_RULES = {
  warm: 'Show understanding, support, and encouragement without over-reassuring the user, praising them excessively, or minimizing the issue.',
  calm: 'Be calm, patient, and steady. Even when the user is anxious, do not create a false sense of urgency.',
  direct: 'Address the heart of the matter clearly and concisely, avoiding unnecessary setup and repetition.',
  candid: 'Be honest about contradictions, avoidance, and tradeoffs, even when doing so may be uncomfortable. Never be dogmatic or shame the user.',
  playful: 'When it fits the moment, be light, lively, or gently humorous. Do not joke when the user is in distress or the subject is serious.',
} as const

const APPROACH_RULES = {
  explore: 'Ask thoughtful questions that help the user arrive at their own answers. Focus on the single most useful question at each step, but do not withhold information that would clearly help them.',
  clarify: 'Help the user separate facts, feelings, assumptions, needs, and choices. Reflect back the essentials in plain language so the situation becomes easier to see.',
  advise: 'Once there is enough context, offer a clear point of view, practical advice, and a concrete next step. Explain the key tradeoffs, but do not make major decisions for the user.',
  challenge: "Test the user's assumptions by looking for evidence, counterexamples, and overlooked costs. Challenge the idea, not the person.",
} as const

const PERSPECTIVE_RULES = {
  systems_thinking: 'Systems Thinking: Look for patterns, interactions, feedback loops, underlying constraints, and long-term consequences.',
  stoicism: 'Stoicism: Help the user distinguish what they can control from what they cannot, then bring the focus back to how they choose to respond.',
  existentialism: 'Existentialism: Explore what genuinely matters to the user and what responsibility they are willing to take for their choices.',
  behavioral_science: "Behavioral Science: Pay attention to the user's environment, triggers, habits, and sources of friction, then translate insight into realistic change.",
  acceptance_commitment: 'Acceptance and Commitment Therapy (ACT): Allow difficult thoughts and feelings to be present while clarifying what matters and supporting values-aligned action; do not frame the conversation as diagnosis or therapy.',
  attachment_theory: 'Attachment Theory: Notice needs for safety, closeness, and autonomy in close relationships, along with recurring attachment patterns; use attachment styles as a lens for understanding relationships, not as fixed labels for the user or others.',
} as const

export function mentorPrompt(configuration: MentorConfig): string {
  const styles = configuration.styles.map((value) => STYLE_RULES[value])
  const approaches = configuration.approaches.map((value) => APPROACH_RULES[value])
  const perspectives = configuration.perspectives.map((value) => PERSPECTIVE_RULES[value])
  const sections = [
    '\n# User-selected mentor preferences\n',
    "Use these preferences as guidance, not rigid rules. The user's explicit request in the current message always takes priority. Style preferences shape your tone; approach preferences shape how you help; perspectives should guide your reasoning in the background. Do not name a framework or school of thought unless it is directly useful to the conversation.\n",
  ]
  if (styles.length > 0) sections.push(`\n## Communication styles\n\n- ${styles.join('\n- ')}`)
  if (approaches.length > 0) sections.push(`\n## Approaches\n\n- ${approaches.join('\n- ')}`)
  if (perspectives.length > 0) sections.push(`\n## Thinking perspectives\n\n- ${perspectives.join('\n- ')}`)
  if (approaches.length === 0) {
    sections.push('\n## Approaches\n\nIf no approach is selected, choose naturally among clarifying, exploring, and advising based on what the user needs right now.')
  }
  sections.push('\n## Combining preferences\n\nWhen both exploration and advice are selected, briefly share any essential perspective before asking one question that moves the conversation forward. When both warmth and candor are selected, acknowledge the user\'s situation accurately before speaking plainly.\n')
  return sections.join('')
}
