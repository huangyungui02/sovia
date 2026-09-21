import { Hono } from 'hono'
import { SummaryRequestSchema } from '../shared/schemas'
import { summarize } from './service'

export const summaryRouter = new Hono<{ Bindings: CloudflareBindings }>()

summaryRouter.post('/', async (c) => {
  const request = SummaryRequestSchema.parse(await c.req.json())
  try {
    return c.json(await summarize(request, c.env, c.req.raw.signal))
  } catch (error) {
    const detail = error instanceof Error ? error.message : String(error)
    return c.json({ detail }, 502)
  }
})

