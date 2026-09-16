import json
import unittest
from unittest.mock import patch
from uuid import uuid4

from fastapi.testclient import TestClient
from langchain_core.messages import AIMessageChunk, HumanMessage

from app.reflection.schemas import MemoryDraft, ProfileContext, ProfilePatch, SessionSummary, SuggestedAction
from main import app


class FakeStructuredModel:
    def __init__(self, parent):
        self.parent = parent

    async def ainvoke(self, messages):
        if not isinstance(messages[-1], HumanMessage):
            raise AssertionError("Summary requests must end with a human message")
        self.parent.summary_messages = messages
        return SessionSummary(
            title="A clear decision",
            summary="The user examined a real tradeoff.",
            memory=MemoryDraft(
                title="I value agency",
                summary="Agency matters.",
                category="Self",
            ),
            actions=[
                SuggestedAction(
                    title="Write down the tradeoff",
                    due_in_days=2,
                )
            ],
            profile_patch=ProfilePatch(matters_to_add=["Freedom"]),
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
    def test_removed_belief_is_ignored_in_legacy_payloads_and_absent_from_schemas(self) -> None:
        for schema in (ProfileContext, ProfilePatch):
            payload = schema.model_validate({"belief": "Old content"}).model_dump()
            self.assertNotIn("belief", payload)
            self.assertNotIn("belief", schema.model_json_schema()["properties"])

    def test_profile_goals_have_no_time_classification(self) -> None:
        profile = ProfileContext.model_validate({
            "goals": ["Create meaningful work"],
            "goal_horizons": ["Long-term"],
        })
        self.assertEqual(profile.goals, ["Create meaningful work"])
        self.assertNotIn("goal_horizons", profile.model_dump())
        self.assertNotIn("goal_horizons", ProfileContext.model_json_schema()["properties"])

    def test_chat_stream_and_summary_share_thread_state(self) -> None:
        thread_id = str(uuid4())
        fake_model = FakeModel()
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                with client.stream(
                    "POST",
                    f"/v1/sessions/{thread_id}/messages",
                    json={"message": "I am deciding"},
                ) as response:
                    events = [json.loads(line) for line in response.iter_lines()]

                self.assertEqual(response.status_code, 200)
                body = "".join(event.get("delta", "") for event in events)
                self.assertEqual(body, "What evidence supports that?\n\n")
                self.assertIn({"type": "options", "options": ["A", "B", "C"]}, events)
                self.assertEqual(events[-1], {"type": "done", "step": 1})

                summary = client.post(f"/v1/sessions/{thread_id}/end")
                self.assertEqual(summary.status_code, 200)
                self.assertEqual(
                    set(summary.json()["memory"]),
                    {"title", "summary", "category"},
                )
                self.assertEqual(summary.json()["memory"]["category"], "Self")
                self.assertEqual(summary.json()["actions"][0]["due_in_days"], 2)
                self.assertEqual(summary.json()["profile_patch"]["matters_to_add"], ["Freedom"])
                self.assertNotIn("belief", summary.json()["profile_patch"])
                self.assertEqual(
                    set(summary.json()["actions"][0]),
                    {"title", "due_in_days"},
                )

    def test_profile_context_and_onboarding_summary_are_reused(self) -> None:
        thread_id = str(uuid4())
        fake_model = FakeModel()
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                with client.stream(
                    "POST",
                    f"/v1/sessions/{thread_id}/messages",
                    json={
                        "message": "I want to understand myself",
                        "onboarding": True,
                        "profile": {
                            "biography": "I build things",
                            "goals": ["Create meaningful work"],
                        },
                    },
                ) as response:
                    list(response.iter_lines())

                with client.stream(
                    "POST",
                    f"/v1/sessions/{thread_id}/messages",
                    json={"message": "I want more freedom"},
                ) as response:
                    list(response.iter_lines())

                summary = client.post(f"/v1/sessions/{thread_id}/end")
                self.assertEqual(summary.status_code, 200)

        for history in fake_model.chat_messages:
            self.assertIn("苏格拉底提问", history[0].content)
            self.assertNotIn("第一次使用", history[0].content)
            self.assertIn("I build things", history[0].content)
            self.assertIn("Create meaningful work", history[0].content)
        self.assertIn("I build things", fake_model.summary_messages[0].content)
        self.assertIn("首次自我审视", fake_model.summary_messages[0].content)
        self.assertIn("Connection", fake_model.summary_messages[0].content)

    def test_memory_category_rejects_unknown_values(self) -> None:
        with self.assertRaises(ValueError):
            MemoryDraft(title="A thought", summary="A summary", category="Other")

    def test_turn_counter_is_not_capped_at_six(self) -> None:
        thread_id = str(uuid4())
        with patch("app.reflection.model.get_model", return_value=FakeModel()):
            with TestClient(app) as client:
                for expected_step in range(1, 8):
                    with client.stream(
                        "POST",
                        f"/v1/sessions/{thread_id}/messages",
                        json={"message": f"Answer {expected_step}"},
                    ) as response:
                        events = [json.loads(line) for line in response.iter_lines()]
                    self.assertEqual(events[-1], {"type": "done", "step": expected_step})


if __name__ == "__main__":
    unittest.main()
