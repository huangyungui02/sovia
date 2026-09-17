# Sovia API

The API keeps conversation state in LangGraph's `InMemorySaver`. State is lost
whenever the server restarts, which is intentional for this prototype.

```bash
cp .env.example .env
# Fill in AI_BASE_URL, AI_API_KEY, and AI_MODEL in .env, then:
uv run python main.py
```

Local development automatically reads `backend/.env`. In a deployment, set the
same variables in the runtime environment; environment variables take precedence
over values in the local file.

The iOS app connects to `http://brucedemacbook-air.local:8000` by default. Override the URL
through the `SOVIA_API_BASE_URL` Xcode build setting, which is copied into the
app's Info.plist.

All three AI settings are required. The backend does not provide a default
model name.

Endpoints:

- `POST /v1/sessions/{thread_id}/messages` streams NDJSON events.
  Send `message` and, when available, the complete locally saved `profile` object.
  Ordinary text and voice reflections supply only the complete profile as saved
  context, sending empty `actions` and `memories` lists to clear any earlier context.
  Daily Reflection supplies action and memory context as described below. Memory
  context includes only title, summary, date, and category, never saved conversations.
  Set `onboarding: true` for a new user's first self-reflection. The profile
  context remains available for later turns and summarization in the same
  in-memory thread. Supplied action and memory lists replace earlier context;
  empty lists clear it, while omitted lists preserve it for older clients.
  For Daily Reflection, send `daily_reflection` with `previous_completed_at`
  (null on the first reflection) and `started_at`. The client freezes context at
  the start: up to three nearest-deadline active actions, and up to three each of
  completed, paused, and cancelled actions after the previous completion and
  through the current start, ordered by newest event. Pausing occurs at the
  deadline. Memories are selected inclusively from the previous completion
  through the current start, newest first, limited to five. The first daily
  reflection uses all history with the same limits. The complete profile is
  still supplied. Daily Reflection is a memory kind with an indexed kind/date
  pair, using the memory's existing date, title, and summary for completion time
  and result. A successful save locks Daily Reflection for the current local
  calendar day; deleting that daily memory removes its home result and day lock. Exiting without ending or a failed summary does not count.
- `POST /v1/sessions/{thread_id}/end` runs the summary node and returns a
  memory, actions that still require confirmation in the app, and a partial
  `profile_patch`. Null text fields mean no change; `*_to_add` arrays only add
  new observations instead of replacing existing profile lists.
- `GET /health` checks whether the process is running.
