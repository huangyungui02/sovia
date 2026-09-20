import { createGoogleGenerativeAI, type GoogleProvider } from '@ai-sdk/google'
import { z } from 'zod'

const SettingsSchema = z.object({
  AI_BASE_URL: z.string().min(1),
  AI_API_KEY: z.string().min(1),
  AI_MODEL: z.string().min(1),
})

export function getModel(bindings: CloudflareBindings): ReturnType<GoogleProvider> {
  const settings = SettingsSchema.parse(bindings)
  const google = createGoogleGenerativeAI({
    baseURL: settings.AI_BASE_URL,
    apiKey: settings.AI_API_KEY,
  })
  return google(settings.AI_MODEL)
}

export const lowThinking = {
  google: { thinkingConfig: { thinkingLevel: 'low' as const } },
}
