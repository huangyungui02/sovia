# Sovia API

The API is stateless. The iOS client owns the conversation and sends the complete
ordered message history with every model request. The backend validates the
request, adds Sovia's system instructions and local profile context, and forwards
it to the model provider.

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

- `POST /v1/reflections/chat` streams NDJSON events. Send `messages` as the full
  alternating conversation beginning and ending with a user message. A message
  is `{ "role": "user" | "assistant", "content": "..." }`. Store streamed
  assistant deltas exactly as returned and include that exact text in the next
  request; keeping the growing prefix byte-for-byte stable allows provider
  context caching to work.
  Also send the locally saved mentor configuration and, when available, the
  complete locally saved `profile` object.
  Ordinary text and voice reflections supply only the complete profile as saved
  context, sending empty `actions` and `memories` lists.
  Check-in supplies action and memory context as described below. Memory
  context includes only title, summary, and date, never saved conversations.
  Onboarding uses four local questions: the user's purpose followed by three
  mentor dimensions. It does not call this endpoint or write its purpose answer
  into the profile. Completing onboarding creates the first one-time task
  (Know Yourself), plus Check-in, Weekly Review, Monthly Reflection, and Year in
  Review as daily, weekly, monthly, and yearly tasks.
  Task sessions send `task` with the task title, prompt, and cadence.
  Completing a one-time task asks the summary model for a tailored
  `next_task`; the app schedules it for the next local day. An
  unfinished one-time task rolls forward locally, and only one remains active at
  a time. Mentor configuration plus profile, action, memory, daily-reflection,
  and task context are sent on every request; the lists may be empty.
  For Check-in, send `daily_reflection` with `previous_completed_at`
  (null on the first reflection) and `started_at`. The client freezes context at
  the start: up to three nearest-deadline active actions, and up to three each of
  completed, paused, and cancelled actions after the previous completion and
  through the current start, ordered by newest event. Pausing occurs at the
  deadline. Memories are selected inclusively from the previous completion
  through the current start, newest first, limited to five. The first daily
  reflection uses all history with the same limits. The complete profile is
  still supplied. Check-in completion uses an indexed memory category/date
  pair, using the memory's existing date, title, and summary for completion time
  and result. A successful save locks Check-in for the current local
  calendar day; deleting that daily memory removes its home result and day lock. Exiting without ending or a failed summary does not count.
- `POST /v1/reflections/summary` accepts the same context plus the complete
  conversation ending with an assistant message. It returns a memory, actions
  that still require confirmation in the app, and a partial
  `profile_patch`, which also requires explicit user confirmation before saving,
  plus `next_task` for completed one-time task sessions.
  Each returned memory also contains hidden retrieval keywords grouped into
  `person`, `subject`, `event`, `state`, `pattern`, and `value`. Every group may
  be empty and contains at most five concise canonical terms. The iOS app stores
  these keywords with the memory but does not display or edit them.
  Null text fields mean no change, empty text clears a field, and `*_to_add` /
  `*_to_remove` arrays update lists without replacing unrelated content.
- `GET /health` checks whether the process is running.

The profile has ten independently editable sections with no per-item timestamps:
`about_me`, `life_context` (text), and `values`, `current_focus`, `goals`,
`desired_changes`, `tensions`, `patterns`, `strengths`, `challenges` (text lists).
`current_focus` contains stage-level themes lasting weeks or months, not daily events
or nested difficulty/help-intent fields. Goals are explicit long-term commitments;
desired changes need not be commitments. Support preferences and open questions
are no longer independent profile fields. Shared definitions and update examples
in `app/reflection/profile_policy.py` are used by both chat and summary prompts.
Updates remain suggestions requiring explicit confirmation in the app. List edits
remove the exact saved text and add its revision, preserving unrelated entries.
The app stores these fields directly, without legacy field mappings or migration logic.
