import { Hono } from 'hono'
import { ReviewRequestSchema } from './schemas'
import { generateReview } from './service'

export const reviewsRouter = new Hono<{ Bindings: CloudflareBindings }>()

reviewsRouter.post('/', async (c) => {
  const request = ReviewRequestSchema.parse(await c.req.json())
  try {
    return c.json(await generateReview(request, c.env, c.req.raw.signal))
  } catch (error) {
    const detail = error instanceof Error ? error.message : String(error)
    return c.json({ detail }, 502)
  }
})
