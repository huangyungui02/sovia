# Sovia Repository Guide

## Structure

- `ios/`: SwiftUI app.
- `backend/`: Hono API on Cloudflare Workers.
- `website/`: Astro site. Follow `website/AGENTS.md` within this directory.

## General

- Keep changes focused and follow existing patterns.
- Do not deploy or publish unless explicitly requested.
- Keep UI minimal and elegant: clear hierarchy, generous spacing, restrained
  color and motion, consistent components, and no unnecessary decoration.
- Preserve accessibility, responsive layouts, and localization.

## Backend

Run from `backend/`:

```bash
pnpm check
pnpm test
```

- Validate request and response boundaries with Zod.
- Preserve the stateless API and NDJSON chat stream.
- Keep secrets in the ignored `.env` locally and Worker secrets remotely.
- Do not hand-edit generated `worker-configuration.d.ts`.

## iOS

- Keep feature code under the matching `ios/Sovia/Features/` directory.
- Prefer native SwiftUI and Observation patterns.
- Put user-facing strings in the string catalog.
- When API contracts change, update `SessionClient`, related models, and tests.

Validate builds from the repository root:

```bash
xcodebuild -project ios/Sovia.xcodeproj \
  -scheme Sovia \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  build
```

## Website

Run from `website/`:

```bash
pnpm build
```

## Shared contracts

When an API contract changes, update backend schemas and tests, then update the
iOS client and its tests in the same change.
