import { Hono } from 'hono'
import { ReplaceTaskRequestSchema } from '../shared/schemas'
import { generateReplacementTask } from './service'

export const tasksRouter = new Hono<{ Bindings: CloudflareBindings }>()

tasksRouter.post('/replace', async (c) => {
  const request = ReplaceTaskRequestSchema.parse(await c.req.json())
  try {
    return c.json(await generateReplacementTask(request, c.env, c.req.raw.signal))
  } catch (error) {
    const detail = error instanceof Error ? error.message : String(error)
    return c.json({ detail }, 502)
  }
})
