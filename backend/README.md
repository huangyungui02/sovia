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
with the `SOVIA_API_BASE_URL` launch environment variable when necessary.

All three AI settings are required. The backend does not provide a default
model name.

Endpoints:

- `POST /v1/sessions/{thread_id}/messages` streams NDJSON events.
- `POST /v1/sessions/{thread_id}/end` runs the summary node and returns a
  memory plus actions that still require confirmation in the app.
- `GET /health` checks whether the process is running.
