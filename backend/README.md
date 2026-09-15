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

The iOS app connects to `http://192.168.2.108:8000` by default. Override the URL
through the `SOVIA_API_BASE_URL` Xcode build setting, which is copied into the
app's Info.plist.

All three AI settings are required. The backend does not provide a default
model name.

Endpoints:

- `POST /v1/sessions/{thread_id}/messages` streams NDJSON events.
  Send `message` and, when available, the locally saved `profile` object.
  Set `onboarding: true` for a new user's first self-reflection. The profile
  context remains available for later turns in the same in-memory thread.
- `POST /v1/sessions/{thread_id}/end` runs the summary node and returns a
  memory, actions that still require confirmation in the app, and a partial
  `profile_patch`. Null text fields mean no change; `*_to_add` arrays only add
  new observations instead of replacing existing profile lists.
- `GET /health` checks whether the process is running.
