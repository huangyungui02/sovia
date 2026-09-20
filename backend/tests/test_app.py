import json
import unittest
from unittest.mock import patch
from uuid import uuid4

from fastapi.testclient import TestClient
from langchain_core.messages import AIMessageChunk, HumanMessage

from app.reflection.schemas import MemoryDraft, MemoryKeywords, MentorConfig, NextTask, ProfileContext, ProfilePatch, SessionSummary, SuggestedAction
from main import app


def message_payload(message: str, **context) -> dict:
    return {
        "message": message,
        "mentor": MentorConfig().model_dump(),
        "actions": [],
        "memories": [],
        **context,
    }


class FakeStructuredModel:
    def __init__(self, parent):
        self.parent = parent

    async def ainvoke(self, messages):
        if not isinstance(messages[-1], HumanMessage):
            raise AssertionError("Summary requests must end with a human message")
        self.parent.summary_messages = messages
        return SessionSummary(
            memory=MemoryDraft(
                title="I value agency",
                summary="Agency matters.",
                keywords=MemoryKeywords(
                    subject=["identity"],
                    state=["uncertainty"],
                    value=["autonomy"],
                ),
            ),
            actions=[
                SuggestedAction(
                    title="Write down the tradeoff",
                    due_in_days=2,
                )
            ],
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

    async def astream(self, messages):
        self.chat_messages.append(messages)
        chunks = [
            "What evidence supports that?",
            "\n\n---JSON_",
            'METADATA---\n{"options":["A","B","C"]}',
        ]
        for chunk in chunks:
            yield AIMessageChunk(content=chunk)

    def with_structured_output(self, schema):
        return FakeStructuredModel(self)


class AppTests(unittest.TestCase):
    def test_mentor_configuration_allows_every_option_and_enforces_values_and_uniqueness(self) -> None:
        config = MentorConfig(
            styles=["warm", "calm", "direct", "candid", "playful"],
            approaches=["explore", "clarify", "advise", "challenge"],
            perspectives=[
                "systems_thinking", "stoicism", "existentialism", "behavioral_science", "acceptance_commitment",
                "attachment_theory"
            ],
        )
        self.assertEqual(len(config.styles), 5)
        self.assertEqual(len(config.approaches), 4)
        self.assertEqual(len(config.perspectives), 6)
        for invalid in (
            {"approaches": ["explore", "explore"]},
            {"perspectives": ["unknown"]},
        ):
            with self.assertRaises(ValueError):
                MentorConfig.model_validate(invalid)

    def test_message_contract_requires_context_and_rejects_unknown_fields(self) -> None:
        from app.reflection.schemas import MessageRequest

        for invalid in (
            {"message": "Hello"},
            message_payload("Hello", unused=True),
            message_payload("Hello", mentor=MentorConfig().model_dump() | {"unused": True}),
            message_payload("Hello", profile={"unused": "Unknown field"}),
            message_payload("Hello", memories=[{
                "title": "Memory", "summary": "Summary", "date": "2026-09-17",
                "unused": [],
            }]),
        ):
            with self.assertRaises(ValueError):
                MessageRequest.model_validate(invalid)

    def test_chat_stream_and_summary_share_thread_state(self) -> None:
        thread_id = str(uuid4())
        fake_model = FakeModel()
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                with client.stream(
                    "POST",
                    f"/v1/sessions/{thread_id}/messages",
                    json=message_payload("I am deciding"),
                ) as response:
                    events = [json.loads(line) for line in response.iter_lines()]

                self.assertEqual(response.status_code, 200)
                body = "".join(event.get("delta", "") for event in events)
                self.assertEqual(body, "What evidence supports that?\n\n")
                self.assertIn({"type": "options", "options": ["A", "B", "C"]}, events)

                summary = client.post(f"/v1/sessions/{thread_id}/end")
                self.assertEqual(summary.status_code, 200)
                self.assertEqual(set(summary.json()), {"memory", "actions", "profile_patch", "next_task"})
                self.assertEqual(
                    set(summary.json()["memory"]),
                    {"title", "summary", "keywords"},
                )
                self.assertEqual(
                    summary.json()["memory"]["keywords"],
                    {
                        "person": [],
                        "subject": ["identity"],
                        "event": [],
                        "state": ["uncertainty"],
                        "pattern": [],
                        "value": ["autonomy"],
                    },
                )
                self.assertEqual(summary.json()["actions"][0]["due_in_days"], 2)
                self.assertEqual(summary.json()["profile_patch"]["values_to_add"], ["Freedom"])
                self.assertEqual(
                    set(summary.json()["actions"][0]),
                    {"title", "due_in_days"},
                )

    def test_profile_context_is_reused_by_chat_and_summary(self) -> None:
        thread_id = str(uuid4())
        fake_model = FakeModel()
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                with client.stream(
                    "POST",
                    f"/v1/sessions/{thread_id}/messages",
                    json=message_payload(
                        "I want to understand myself",
                        profile={
                            "about_me": "I build things",
                            "current_focus": ["Whether to change jobs", "Stability or freedom?"],
                            "desired_changes": ["More room for myself"],
                            "goals": ["Create meaningful work"],
                            "strengths": ["Design experience"],
                            "challenges": ["Limited savings"],
                        },
                    ),
                ) as response:
                    list(response.iter_lines())

                with client.stream(
                    "POST",
                    f"/v1/sessions/{thread_id}/messages",
                    json=message_payload("I want more freedom"),
                ) as response:
                    list(response.iter_lines())

                summary = client.post(f"/v1/sessions/{thread_id}/end")
                self.assertEqual(summary.status_code, 200)

        for history in fake_model.chat_messages:
            self.assertIn("User-selected mentor preferences", history[0].content)
            self.assertIn("I build things", history[0].content)
            self.assertIn("Create meaningful work", history[0].content)
        for history in [*fake_model.chat_messages, fake_model.summary_messages]:
            for value in ["Whether to change jobs", "Stability or freedom?", "More room for myself", "Design experience", "Limited savings"]:
                self.assertIn(value, history[0].content)
        self.assertIn("I build things", fake_model.summary_messages[0].content)

    def test_mentor_configuration_shapes_chat_but_not_summary_instructions(self) -> None:
        thread_id = str(uuid4())
        fake_model = FakeModel()
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                response = client.post(f"/v1/sessions/{thread_id}/messages", json=message_payload(
                    "Help me decide",
                    mentor={
                        "styles": ["playful"],
                        "approaches": ["advise"],
                        "perspectives": ["existentialism"],
                    },
                ))
                self.assertEqual(response.status_code, 200)
                summary = client.post(f"/v1/sessions/{thread_id}/end")
                self.assertEqual(summary.status_code, 200)

        chat_prompt = fake_model.chat_messages[0][0].content
        summary_prompt = fake_model.summary_messages[0].content
        self.assertIn("gently humorous", chat_prompt)
        self.assertIn("concrete next step", chat_prompt)
        self.assertIn("Existentialism", chat_prompt)
        self.assertIn("responsibility they are willing to take", chat_prompt)
        self.assertNotIn("gently humorous", summary_prompt)
        self.assertNotIn("User-selected mentor preferences", summary_prompt)

    def test_chat_prompt_requires_plain_text_output(self) -> None:
        thread_id = str(uuid4())
        fake_model = FakeModel()
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                response = client.post(
                    f"/v1/sessions/{thread_id}/messages",
                    json=message_payload("Help me think"),
                )
                self.assertEqual(response.status_code, 200)

        prompt = fake_model.chat_messages[0][0].content
        self.assertIn("plain text", prompt)
        self.assertIn("Do not use Markdown headings", prompt)
        self.assertIn("suggested replies must follow the same plain-text rule", prompt)

    def test_latest_mentor_configuration_replaces_the_previous_one(self) -> None:
        thread_id = str(uuid4())
        fake_model = FakeModel()
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                for mentor in (
                    {"styles": ["warm"], "approaches": ["explore"], "perspectives": []},
                    {"styles": ["direct"], "approaches": ["advise"], "perspectives": []},
                ):
                    response = client.post(
                        f"/v1/sessions/{thread_id}/messages",
                        json=message_payload("Continue", mentor=mentor),
                    )
                    self.assertEqual(response.status_code, 200)

        self.assertIn("understanding, support, and encouragement", fake_model.chat_messages[0][0].content)
        self.assertNotIn("understanding, support, and encouragement", fake_model.chat_messages[1][0].content)
        self.assertIn("clearly and concisely", fake_model.chat_messages[1][0].content)

    def test_saved_actions_and_memories_are_reused_replaced_and_cleared(self) -> None:
        thread_id = str(uuid4())
        fake_model = FakeModel()
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                initial = message_payload(
                    "Think with me",
                    profile={"about_me": "Complete profile background"},
                    actions=[{
                        "title": "An existing action", "status": "active",
                        "due_date": "2026-09-18T00:00:00Z",
                    }],
                    memories=[{
                        "title": "A past insight", "summary": "A saved summary",
                        "date": "2026-09-16T00:00:00Z",
                    }],
                )
                for payload in (initial, initial | {"message": "Continue"}):
                    response = client.post(f"/v1/sessions/{thread_id}/messages", json=payload)
                    self.assertEqual(response.status_code, 200)
                summary = client.post(f"/v1/sessions/{thread_id}/end")
                self.assertEqual(summary.status_code, 200)
                for history in [*fake_model.chat_messages, fake_model.summary_messages]:
                    self.assertIn("An existing action", history[0].content)
                    self.assertIn("A saved summary", history[0].content)
                    self.assertIn("Complete profile background", history[0].content)

                client.post(f"/v1/sessions/{thread_id}/messages", json=message_payload(
                    "Update", actions=[],
                    memories=[{
                        "title": "Replacement", "summary": "New saved summary",
                        "date": "2026-09-17T00:00:00Z",
                    }],
                ))
                prompt = fake_model.chat_messages[-1][0].content
                self.assertNotIn("An existing action", prompt)
                self.assertNotIn("A saved summary", prompt)
                self.assertIn("New saved summary", prompt)

                client.post(
                    f"/v1/sessions/{thread_id}/messages",
                    json=message_payload("Clear"),
                )
                self.assertEqual(client.post(f"/v1/sessions/{thread_id}/end").status_code, 200)
                self.assertNotIn("New saved summary", fake_model.summary_messages[0].content)
                self.assertIn("Complete profile background", fake_model.summary_messages[0].content)

    def test_daily_reflection_window_is_available_to_chat_and_summary(self) -> None:
        fake_model = FakeModel()
        thread_id = str(uuid4())
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                daily_payload = message_payload(
                    "My daily reflection",
                    daily_reflection={
                        "previous_completed_at": "2026-09-15T12:00:00Z",
                        "started_at": "2026-09-17T12:00:00Z",
                    },
                    actions=[{"title": "Recent completion", "status": "completed",
                             "due_date": "2026-09-16T00:00:00Z", "completed_at": "2026-09-16T12:00:00Z"}],
                )
                for payload in (daily_payload, daily_payload | {"message": "Continue reflecting"}):
                    response = client.post(f"/v1/sessions/{thread_id}/messages", json=payload)
                    self.assertEqual(response.status_code, 200)
                self.assertEqual(client.post(f"/v1/sessions/{thread_id}/end").status_code, 200)
        for history in [*fake_model.chat_messages, fake_model.summary_messages]:
            self.assertIn("Check-in", history[0].content)
            self.assertIn("2026-09-15T12:00:00Z", history[0].content)
            self.assertIn("2026-09-17T12:00:00Z", history[0].content)
            self.assertIn("ordered from most to least recent", history[0].content)
            self.assertNotIn("user's current local date", history[0].content)

    def test_one_time_task_is_available_to_chat_and_summary(self) -> None:
        fake_model = FakeModel()
        thread_id = str(uuid4())
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                payload = message_payload(
                    "Start",
                    task={
                        "title": "Know Yourself",
                        "prompt": "Explore what matters to me",
                        "cadence": "oneTime",
                    },
                )
                self.assertEqual(client.post(f"/v1/sessions/{thread_id}/messages", json=payload).status_code, 200)
                summary = client.post(f"/v1/sessions/{thread_id}/end")
                self.assertEqual(summary.status_code, 200)
                self.assertEqual(summary.json()["next_task"]["title"], "Explore what matters next")

        for history in [*fake_model.chat_messages, fake_model.summary_messages]:
            self.assertIn("Know Yourself", history[0].content)
            self.assertIn("Explore what matters to me", history[0].content)
            self.assertIn("oneTime", history[0].content)

    def test_request_rejects_more_than_five_memories(self) -> None:
        with TestClient(app) as client:
            response = client.post(f"/v1/sessions/{uuid4()}/messages", json=message_payload(
                "Hello", memories=[{
                    "title": "Memory", "summary": "Summary",
                    "date": "2026-09-17",
                }] * 6,
            ))
        self.assertEqual(response.status_code, 422)

    def test_memory_schemas_keep_classification_private_and_include_retrieval_keywords(self) -> None:
        from app.reflection.schemas import MemoryContext

        self.assertEqual(set(MemoryDraft.model_fields), {"title", "summary", "keywords"})
        self.assertEqual(
            set(MemoryKeywords.model_fields),
            {"person", "subject", "event", "state", "pattern", "value"},
        )
        self.assertEqual(set(MemoryContext.model_fields), {"title", "summary", "date"})

    def test_memory_keywords_allow_empty_dimensions_and_limit_each_dimension(self) -> None:
        self.assertEqual(MemoryKeywords().model_dump(), {
            "person": [], "subject": [], "event": [], "state": [], "pattern": [], "value": [],
        })
        self.assertEqual(
            MemoryKeywords(state=["  self-doubt ", "SELF-DOUBT", " "]).state,
            ["self-doubt"],
        )
        with self.assertRaises(ValueError):
            MemoryKeywords(subject=[f"subject-{index}" for index in range(6)])

    def test_suggested_action_requires_an_explicit_deadline(self) -> None:
        with self.assertRaises(ValueError):
            SuggestedAction(title="Take the next step")

if __name__ == "__main__":
    unittest.main()
