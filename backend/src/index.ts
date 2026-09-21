import { Hono } from 'hono'
import { ZodError } from 'zod'
import { chatRouter } from './chat/router'
import { summaryRouter } from './summary/router'

export const app = new Hono<{ Bindings: CloudflareBindings }>()

app.route('/v1/chat', chatRouter)
app.route('/v1/summary', summaryRouter)

app.get('/health', (c) => c.json({ status: 'ok' }))

app.onError((error, c) => {
  if (error instanceof ZodError) {
    return c.json({ detail: error.issues }, 422)
  }
  if (error instanceof SyntaxError) {
    return c.json({ detail: 'Invalid JSON request body' }, 422)
  }
  console.error(JSON.stringify({ message: 'Unhandled request error', error: error.message }))
  return c.json({ detail: 'Internal server error' }, 500)
})

export default app
