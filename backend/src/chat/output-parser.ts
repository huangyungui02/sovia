export const METADATA_MARKER = '---JSON_METADATA---'
export const DEFAULT_OPTIONS = [
  'What assumption am I making?',
  'What would I choose without fear?',
  'I need to think about this differently.',
]

export function parseMetadata(raw: string): string[] {
  const cleaned = raw.trim().replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/, '')
  try {
    const value: unknown = JSON.parse(cleaned)
    if (typeof value === 'object' && value !== null && 'options' in value && Array.isArray(value.options)) {
      const options = value.options.map(String).map((item) => item.trim()).filter(Boolean)
      if (options.length >= 3) return options.slice(0, 3)
    }
  } catch {
    // A malformed model suffix should not break the user-visible response.
  }
  return [...DEFAULT_OPTIONS]
}

export type CoachEvent =
  | { type: 'delta'; delta: string }
  | { type: 'options'; options: string[] }

export async function* splitCoachStream(chunks: AsyncIterable<string>): AsyncGenerator<CoachEvent> {
  let pending = ''
  let metadata = ''
  let foundMarker = false
  const tailSize = METADATA_MARKER.length - 1

  for await (const chunk of chunks) {
    if (!chunk) continue
    if (foundMarker) {
      metadata += chunk
      continue
    }
    pending += chunk
    const markerIndex = pending.indexOf(METADATA_MARKER)
    if (markerIndex >= 0) {
      const body = pending.slice(0, markerIndex)
      if (body) yield { type: 'delta', delta: body }
      metadata = pending.slice(markerIndex + METADATA_MARKER.length)
      pending = ''
      foundMarker = true
      continue
    }
    if (pending.length > tailSize) {
      const safeText = pending.slice(0, -tailSize)
      pending = pending.slice(-tailSize)
      if (safeText) yield { type: 'delta', delta: safeText }
    }
  }
  if (!foundMarker && pending) yield { type: 'delta', delta: pending }
  yield { type: 'options', options: foundMarker ? parseMetadata(metadata) : [...DEFAULT_OPTIONS] }
}

