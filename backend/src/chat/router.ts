import { Hono } from 'hono'
import { ChatRequestSchema } from '../shared/schemas'
import { streamChat } from './service'

const encoder = new TextEncoder()

export const chatRouter = new Hono<{ Bindings: CloudflareBindings }>()

chatRouter.post('/', async (c) => {
  const request = ChatRequestSchema.parse(await c.req.json())
  const stream = new ReadableStream<Uint8Array>({
    async start(controller) {
      try {
        for await (const event of streamChat(request, c.env, c.req.raw.signal)) {
          controller.enqueue(encoder.encode(`${JSON.stringify(event)}\n`))
        }
      } catch (error) {
        if (!c.req.raw.signal.aborted) {
          const message = error instanceof Error ? error.message : String(error)
          controller.enqueue(encoder.encode(`${JSON.stringify({ type: 'error', message })}\n`))
        }
      } finally {
        controller.close()
      }
    },
  })
  return new Response(stream, {
    headers: {
      'content-type': 'application/x-ndjson; charset=UTF-8',
      'cache-control': 'no-cache',
    },
  })
})

