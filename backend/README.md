# Sovia Hono API

Cloudflare Workers + Hono implementation of the stateless Sovia AI gateway. It
uses Vercel AI SDK with the Google Generative AI provider and Zod for request
and structured-output validation.

## Local development

```bash
pnpm install
cp .env.example .env
# Fill in AI_BASE_URL, AI_API_KEY, and AI_MODEL.
pnpm dev
```

For Cloudflare AI Gateway with Google AI Studio, `AI_BASE_URL` must include the
provider API version and end with `/google-ai-studio/v1`.

The API contract is unchanged from `backend`:

- `POST /v1/chat` returns `application/x-ndjson` events (`delta`, `options`, or `error`).
- `POST /v1/summary` returns the structured session summary.
- `GET /health` returns `{ "status": "ok" }`.

All requests remain stateless: the client sends the complete conversation and
saved context each time.

## Validation

```bash
pnpm check
pnpm test
```

`pnpm check` regenerates the ignored `worker-configuration.d.ts` before running
TypeScript.

## Deployment

The same ignored `.env` file is uploaded as Worker secrets during deployment:

```bash
pnpm run deploy
```
