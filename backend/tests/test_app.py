import json
import unittest
from unittest.mock import patch

from fastapi.testclient import TestClient
from langchain_core.messages import AIMessage, AIMessageChunk, HumanMessage

from app.features.chat.schemas import ChatRequest
from app.features.shared.schemas import MemoryContext, MentorConfig
from app.features.summarize.schemas import (
    MemoryDraft,
    MemoryKeywords,
    NextTask,
    ProfilePatch,
    SessionSummary,
    SuggestedAction,
    SummaryRequest,
)
from main import app


def messages(*contents: str) -> list[dict[str, str]]:
    return [
        {"role": "user" if index % 2 == 0 else "assistant", "content": content}
        for index, content in enumerate(contents)
    ]


def request_payload(conversation: list[dict[str, str]], **context) -> dict:
    return {
        "messages": conversation,
        "mentor": MentorConfig().model_dump(),
        "actions": [],
        "memories": [],
        **context,
    }


class FakeStructuredModel:
    def __init__(self, parent):
        self.parent = parent

    async def ainvoke(self, history):
        if not isinstance(history[-1], HumanMessage):
            raise AssertionError("Summary requests must end with a human message")
        self.parent.summary_messages = history
        return SessionSummary(
            memory=MemoryDraft(
                title="I value agency",
                summary="Agency matters.",
                keywords=MemoryKeywords(subject=["identity"], value=["autonomy"]),
            ),
            actions=[SuggestedAction(title="Write down the tradeoff", due_in_days=2)],
            profile_patch=ProfilePatch(values_to_add=["Freedom"]),
            next_task=NextTask(
                title="Explore what matters next",
                prompt="Explore the next relevant part of the user's life, one question at a time.",
            ),
        )


class FakeModel:
    def __init__(self):
        self.chat_messages = []
        self.summary_messages = []

    async def astream(self, history):
        self.chat_messages.append(history)
        for chunk in (
            "What evidence supports that?",
            "\n\n---JSON_",
            'METADATA---\n{"options":["A","B","C"]}',
        ):
            yield AIMessageChunk(content=chunk)

    def with_structured_output(self, schema):
        self.structured_schema = schema
        return FakeStructuredModel(self)


class AppTests(unittest.TestCase):
    def test_mentor_configuration_enforces_values_and_uniqueness(self) -> None:
        config = MentorConfig(
            styles=["warm", "calm", "direct", "candid", "playful"],
            approaches=["explore", "clarify", "advise", "challenge"],
            perspectives=[
                "systems_thinking",
                "stoicism",
                "existentialism",
                "behavioral_science",
                "acceptance_commitment",
                "attachment_theory",
            ],
        )
        self.assertEqual(len(config.styles), 5)
        with self.assertRaises(ValueError):
            MentorConfig(approaches=["explore", "explore"])
        with self.assertRaises(ValueError):
            MentorConfig(perspectives=["unknown"])

    def test_request_requires_complete_alternating_conversation(self) -> None:
        for invalid in (
            request_payload([]),
            request_payload(messages("Hello", "Answer")),
            request_payload([{"role": "assistant", "content": "Answer"}]),
            request_payload([{"role": "user", "content": "   "}]),
            request_payload(messages("Hello"), unused=True),
        ):
            with self.assertRaises(ValueError):
                ChatRequest.model_validate(invalid)

        with self.assertRaises(ValueError):
            SummaryRequest.model_validate(request_payload(messages("Hello")))

    def test_chat_streams_without_server_session_state(self) -> None:
        fake_model = FakeModel()
        with patch("app.features.chat.service.get_model", return_value=fake_model):
            with TestClient(app) as client:
                with client.stream(
                    "POST",
                    "/v1/chat",
                    json=request_payload(messages("I am deciding")),
                ) as response:
                    events = [json.loads(line) for line in response.iter_lines()]

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            "".join(event.get("delta", "") for event in events),
            "What evidence supports that?\n\n",
        )
        self.assertIn({"type": "options", "options": ["A", "B", "C"]}, events)
        self.assertEqual(fake_model.chat_messages[0][1].content, "I am deciding")

    def test_chat_prompt_keeps_plain_text_and_mentor_preferences(self) -> None:
        fake_model = FakeModel()
        payload = request_payload(
            messages("Help me decide"),
            mentor={
                "styles": ["playful"],
                "approaches": ["advise"],
                "perspectives": ["existentialism"],
            },
        )
        with patch("app.features.chat.service.get_model", return_value=fake_model):
            with TestClient(app) as client:
                response = client.post("/v1/chat", json=payload)

        self.assertEqual(response.status_code, 200)
        prompt = fake_model.chat_messages[0][0].content
        for phrase in ("plain text", "Do not use Markdown headings", "gently humorous", "Existentialism"):
            self.assertIn(phrase, prompt)

    def test_next_request_preserves_the_exact_cached_prefix(self) -> None:
        fake_model = FakeModel()
        assistant_response = "What evidence supports that?\n\n"
        with patch("app.features.chat.service.get_model", return_value=fake_model):
            with TestClient(app) as client:
                client.post(
                    "/v1/chat",
                    json=request_payload(messages("First question")),
                )
                client.post(
                    "/v1/chat",
                    json=request_payload(messages("First question", assistant_response, "Second question")),
                )

        first, second = fake_model.chat_messages
        self.assertEqual(first[0].content, second[0].content)
        self.assertEqual(first[1].content, second[1].content)
        self.assertIsInstance(second[2], AIMessage)
        self.assertEqual(second[2].content, assistant_response)
        self.assertEqual(second[3].content, "Second question")

    def test_context_is_rebuilt_deterministically_on_every_request(self) -> None:
        fake_model = FakeModel()
        context = {
            "profile": {"about_me": "I build things", "goals": ["Meaningful work"]},
            "actions": [{
                "title": "Make a decision",
                "status": "active",
                "due_date": "2026-09-30T00:00:00Z",
            }],
            "memories": [{
                "title": "A past insight",
                "summary": "Freedom matters",
                "date": "2026-09-17T00:00:00Z",
            }],
            "daily_reflection": {
                "previous_completed_at": "2026-09-15T12:00:00Z",
                "started_at": "2026-09-17T12:00:00Z",
            },
        }
        with patch("app.features.chat.service.get_model", return_value=fake_model):
            with TestClient(app) as client:
                client.post(
                    "/v1/chat",
                    json=request_payload(messages("First"), **context),
                )
                client.post(
                    "/v1/chat",
                    json=request_payload(messages("First", "Reply", "Second"), **context),
                )

        self.assertEqual(fake_model.chat_messages[0][0].content, fake_model.chat_messages[1][0].content)
        prompt = fake_model.chat_messages[0][0].content
        for value in ("I build things", "Meaningful work", "Make a decision", "Freedom matters", "Check-in"):
            self.assertIn(value, prompt)

    def test_summary_uses_the_conversation_supplied_by_the_client(self) -> None:
        fake_model = FakeModel()
        conversation = messages("I am deciding", "What evidence supports that?\n\n")
        with patch("app.features.summarize.service.get_model", return_value=fake_model):
            with TestClient(app) as client:
                response = client.post(
                    "/v1/summary",
                    json=request_payload(conversation),
                )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(set(response.json()), {"memory", "actions", "profile_patch", "next_task"})
        self.assertEqual(response.json()["next_task"], None)
        supplied = fake_model.summary_messages[1:-1]
        self.assertEqual([message.content for message in supplied], [item["content"] for item in conversation])
        self.assertEqual(response.json()["memory"]["keywords"]["subject"], ["identity"])

    def test_one_time_task_summary_requires_and_returns_next_task(self) -> None:
        fake_model = FakeModel()
        payload = request_payload(
            messages("Start", "Let's explore."),
            task={
                "title": "Know Yourself",
                "prompt": "Explore what matters to me",
                "cadence": "oneTime",
            },
        )
        with patch("app.features.summarize.service.get_model", return_value=fake_model):
            with TestClient(app) as client:
                response = client.post("/v1/summary", json=payload)

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["next_task"]["title"], "Explore what matters next")

    def test_memory_keywords_normalize_and_limit_each_dimension(self) -> None:
        self.assertEqual(
            MemoryKeywords(state=["  self-doubt ", "SELF-DOUBT", " "]).state,
            ["self-doubt"],
        )
        with self.assertRaises(ValueError):
            MemoryKeywords(subject=[f"subject-{index}" for index in range(6)])

    def test_context_and_output_schemas_keep_their_limits(self) -> None:
        with TestClient(app) as client:
            response = client.post(
                "/v1/chat",
                json=request_payload(
                    messages("Hello"),
                    memories=[{
                        "title": "Memory",
                        "summary": "Summary",
                        "date": "2026-09-17",
                    }] * 6,
                ),
            )
        self.assertEqual(response.status_code, 422)
        self.assertEqual(set(MemoryContext.model_fields), {"title", "summary", "date"})
        with self.assertRaises(ValueError):
            SuggestedAction(title="Take the next step")


if __name__ == "__main__":
    unittest.main()
