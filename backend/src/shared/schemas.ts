import { z } from 'zod'

const strictObject = <T extends z.ZodRawShape>(shape: T) => z.strictObject(shape)

export const PROFILE_FIELDS = {
  about_me: "About me: Important parts of the user's identity, background, and life story, such as their work, family roles, or experiences that have had a lasting impact.",
  life_context: "Life context: The circumstances shaping the user's life right now, including their stage of life, living situation, and ongoing responsibilities. This context helps you judge which choices and actions are realistic for them.",
  current_focus: 'Current focus: An issue or pursuit that is holding the user\'s attention over an extended period, such as considering a career change, adjusting to a new city, or making sense of a relationship. This field connects recent experiences and helps future conversations pick up the same thread.',
  values: "What matters to me: Anything the user explicitly says matters to them, along with why it matters. This may include principles, people, relationships, pursuits, or ways of living. Do not force the information into a preset category, limit it to emotional attachments or relationships, or ask the user to rank what matters. Preserve the user's language and intended meaning instead of turning every concrete concern into an abstract value.",
  goals: "Long-term goals: Outcomes the user has clearly decided to work toward over time, such as finishing a degree, building a career, or investing in an important relationship. Capture both the goal and the user's commitment to it.",
  desired_changes: 'Changes I want: Changes the user would like to see in how they live, feel, or behave, such as feeling more at ease, speaking up more confidently, or relying less on other people\'s approval. The user may want a change before they know how to make it happen.',
  tensions: 'Inner tensions: Wants or values that both matter to the user but are hard to reconcile. Describe the two sides and how they pull against each other, such as wanting more freedom while valuing the security of stability.',
  patterns: 'Behavioral patterns: Behaviors or reactions that recur in similar situations and that the user recognizes in themselves. When possible, capture the link between the situation and the response, such as giving in during conflict and feeling hurt afterward.',
  strengths: 'Capabilities and strengths: Skills, experience, and personal qualities the user already has and can draw on or continue to develop, such as coordination, professional expertise, or a strong capacity for learning.',
  challenges: "Constraints and challenges: Ongoing conditions that make the user's choices, actions, or growth more difficult, such as financial pressure, limited time because of caregiving responsibilities, or a long-standing learning difficulty. Describe the practical impact in specific, neutral terms.",
} as const

export const ProfileContextSchema = strictObject({
  about_me: z.string().default('').describe(PROFILE_FIELDS.about_me),
  life_context: z.string().default('').describe(PROFILE_FIELDS.life_context),
  current_focus: z.array(z.string()).default([]).describe(PROFILE_FIELDS.current_focus),
  values: z.array(z.string()).default([]).describe(PROFILE_FIELDS.values),
  goals: z.array(z.string()).default([]).describe(PROFILE_FIELDS.goals),
  desired_changes: z.array(z.string()).default([]).describe(PROFILE_FIELDS.desired_changes),
  tensions: z.array(z.string()).default([]).describe(PROFILE_FIELDS.tensions),
  patterns: z.array(z.string()).default([]).describe(PROFILE_FIELDS.patterns),
  strengths: z.array(z.string()).default([]).describe(PROFILE_FIELDS.strengths),
  challenges: z.array(z.string()).default([]).describe(PROFILE_FIELDS.challenges),
})

export const ActionContextSchema = strictObject({
  title: z.string(),
  status: z.enum(['active', 'paused', 'abandoned', 'completed']),
  due_date: z.string(),
  created_at: z.string().optional(),
  completed_at: z.string().nullable().default(null),
  abandoned_at: z.string().nullable().default(null),
  cancellation_reason: z.string().nullable().default(null),
})

export const MemoryContextSchema = strictObject({
  title: z.string(),
  summary: z.string(),
  date: z.string(),
})

export const DailyReflectionContextSchema = strictObject({
  previous_completed_at: z.string().nullable().default(null),
  started_at: z.string(),
})

export const TaskContextSchema = strictObject({
  title: z.string(),
  prompt: z.string(),
  cadence: z.enum(['oneTime', 'daily']),
})

export const ReplaceTaskRequestSchema = strictObject({
  current_task: strictObject({
    title: z.string().min(1),
    description: z.string(),
    prompt: z.string().min(1),
  }),
  previous_titles: z.array(z.string()).max(30).default([]),
  profile: ProfileContextSchema.nullable().default(null),
  memories: z.array(MemoryContextSchema).max(5).default([]),
})

const unique = (values: readonly string[]) => new Set(values).size === values.length

export const MentorConfigSchema = strictObject({
  styles: z.array(z.enum(['warm', 'calm', 'direct', 'candid', 'playful'])).default(['warm', 'direct', 'candid']),
  approaches: z.array(z.enum(['explore', 'clarify', 'advise', 'challenge'])).default(['explore', 'challenge']),
  lenses: z.array(z.enum([
    'systems_thinking',
    'stoicism',
    'existentialism',
    'behavioral_science',
    'acceptance_commitment',
    'attachment_theory',
  ])).default(['systems_thinking', 'stoicism', 'behavioral_science']),
}).superRefine((value, context) => {
  for (const field of ['styles', 'approaches', 'lenses'] as const) {
    if (!unique(value[field])) {
      context.addIssue({ code: 'custom', path: [field], message: `${field} must not contain duplicates` })
    }
  }
})

export const ConversationMessageSchema = strictObject({
  role: z.enum(['user', 'assistant']),
  content: z.string().min(1).max(400_000).refine((content) => content.trim().length > 0, {
    message: 'message content cannot be blank',
  }),
})

const conversationShape = {
  messages: z.array(ConversationMessageSchema).min(1).max(200),
  profile: ProfileContextSchema.nullable().default(null),
  mentor: MentorConfigSchema,
  actions: z.array(ActionContextSchema),
  memories: z.array(MemoryContextSchema),
  daily_reflection: DailyReflectionContextSchema.nullable().default(null),
  task: TaskContextSchema.nullable().default(null),
} satisfies z.ZodRawShape

function validateConversation(
  value: { messages: Array<{ role: 'user' | 'assistant' }> },
  context: z.RefinementCtx,
  endingRole: 'user' | 'assistant',
) {
  let expectedRole: 'user' | 'assistant' = 'user'
  for (const [index, message] of value.messages.entries()) {
    if (message.role !== expectedRole) {
      context.addIssue({
        code: 'custom',
        path: ['messages', index, 'role'],
        message: 'messages must start with user and alternate roles',
      })
      break
    }
    expectedRole = expectedRole === 'user' ? 'assistant' : 'user'
  }
  if (value.messages.at(-1)?.role !== endingRole) {
    context.addIssue({
      code: 'custom',
      path: ['messages'],
      message: `${endingRole === 'user' ? 'chat' : 'summary'} messages must end with an ${endingRole} message`,
    })
  }
}

export const ChatRequestSchema = strictObject(conversationShape).superRefine((value, context) => {
  validateConversation(value, context, 'user')
})

export const SummaryRequestSchema = strictObject(conversationShape).superRefine((value, context) => {
  validateConversation(value, context, 'assistant')
})

export type ChatRequest = z.infer<typeof ChatRequestSchema>
export type SummaryRequest = z.infer<typeof SummaryRequestSchema>
export type MentorConfig = z.infer<typeof MentorConfigSchema>
export type ReplaceTaskRequest = z.infer<typeof ReplaceTaskRequestSchema>
