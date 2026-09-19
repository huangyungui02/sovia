import json
import unittest
from unittest.mock import patch
from uuid import uuid4

from fastapi.testclient import TestClient
from langchain_core.messages import AIMessageChunk, HumanMessage

from app.reflection.schemas import MemoryDraft, MentorConfig, ProfileContext, ProfilePatch, SessionSummary, SuggestedAction
from main import app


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
            ),
            actions=[
                SuggestedAction(
                    title="Write down the tradeoff",
                    due_in_days=2,
                )
            ],
            profile_patch=ProfilePatch(values_to_add=["Freedom"]),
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
        self.assertEqual(config.version, 1)
        for invalid in (
            {"approaches": ["explore", "explore"]},
            {"perspectives": ["unknown"]},
            {"version": 2},
        ):
            with self.assertRaises(ValueError):
                MentorConfig.model_validate(invalid)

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
                self.assertEqual(set(summary.json()), {"memory", "actions", "profile_patch"})
                self.assertEqual(
                    set(summary.json()["memory"]),
                    {"title", "summary"},
                )
                self.assertEqual(summary.json()["actions"][0]["due_in_days"], 2)
                self.assertEqual(summary.json()["profile_patch"]["values_to_add"], ["Freedom"])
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
                            "about_me": "I build things",
                            "current_focus": ["Whether to change jobs", "Stability or freedom?"],
                            "desired_changes": ["More room for myself"],
                            "goals": ["Create meaningful work"],
                            "strengths": ["Design experience"],
                            "challenges": ["Limited savings"],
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
            self.assertIn("用户选择的导师偏好", history[0].content)
            self.assertNotIn("第一次使用", history[0].content)
            self.assertIn("I build things", history[0].content)
            self.assertIn("Create meaningful work", history[0].content)
        for history in [*fake_model.chat_messages, fake_model.summary_messages]:
            for value in ["Whether to change jobs", "Stability or freedom?", "More room for myself", "Design experience", "Limited savings"]:
                self.assertIn(value, history[0].content)
        self.assertIn("I build things", fake_model.summary_messages[0].content)
        self.assertIn("首次自我审视", fake_model.summary_messages[0].content)

    def test_mentor_configuration_shapes_chat_but_not_summary_instructions(self) -> None:
        thread_id = str(uuid4())
        fake_model = FakeModel()
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                response = client.post(f"/v1/sessions/{thread_id}/messages", json={
                    "message": "Help me decide",
                    "mentor": {
                        "styles": ["playful"],
                        "approaches": ["advise"],
                        "perspectives": ["existentialism"],
                        "version": 1,
                    },
                })
                self.assertEqual(response.status_code, 200)
                self.assertEqual(client.post(f"/v1/sessions/{thread_id}/end").status_code, 200)

        chat_prompt = fake_model.chat_messages[0][0].content
        summary_prompt = fake_model.summary_messages[0].content
        self.assertIn("克制的幽默", chat_prompt)
        self.assertIn("具体下一步", chat_prompt)
        self.assertIn("存在主义（Existentialism）", chat_prompt)
        self.assertIn("承担什么责任", chat_prompt)
        self.assertNotIn("克制的幽默", summary_prompt)
        self.assertNotIn("用户选择的导师偏好", summary_prompt)

    def test_latest_mentor_configuration_replaces_the_previous_one(self) -> None:
        thread_id = str(uuid4())
        fake_model = FakeModel()
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                for mentor in (
                    {"styles": ["warm"], "approaches": ["explore"], "perspectives": []},
                    {"styles": ["direct"], "approaches": ["advise"], "perspectives": []},
                ):
                    response = client.post(f"/v1/sessions/{thread_id}/messages", json={
                        "message": "Continue", "mentor": mentor,
                    })
                    self.assertEqual(response.status_code, 200)

        self.assertIn("理解、支持和鼓励", fake_model.chat_messages[0][0].content)
        self.assertNotIn("理解、支持和鼓励", fake_model.chat_messages[1][0].content)
        self.assertIn("清楚、简洁", fake_model.chat_messages[1][0].content)

    def test_saved_actions_and_memories_are_reused_replaced_and_cleared(self) -> None:
        thread_id = str(uuid4())
        fake_model = FakeModel()
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                initial = {
                    "message": "Think with me",
                    "profile": {"about_me": "Complete profile background"},
                    "actions": [{
                        "title": "An existing action", "status": "active",
                        "due_date": "2026-09-18T00:00:00Z",
                    }],
                    "memories": [{
                        "title": "A past insight", "summary": "A saved summary",
                        "date": "2026-09-16T00:00:00Z",
                        "conversation": [{"userMessage": "Do not send this dialogue"}],
                    }],
                }
                for payload in (initial, {"message": "Continue"}):
                    response = client.post(f"/v1/sessions/{thread_id}/messages", json=payload)
                    self.assertEqual(response.status_code, 200)
                self.assertEqual(client.post(f"/v1/sessions/{thread_id}/end").status_code, 200)
                for history in [*fake_model.chat_messages, fake_model.summary_messages]:
                    self.assertIn("An existing action", history[0].content)
                    self.assertIn("A saved summary", history[0].content)
                    self.assertIn("Complete profile background", history[0].content)
                    self.assertNotIn("Do not send this dialogue", history[0].content)

                client.post(f"/v1/sessions/{thread_id}/messages", json={
                    "message": "Update", "actions": [],
                    "memories": [{
                        "title": "Replacement", "summary": "New saved summary",
                        "date": "2026-09-17T00:00:00Z",
                    }],
                })
                prompt = fake_model.chat_messages[-1][0].content
                self.assertNotIn("An existing action", prompt)
                self.assertNotIn("A saved summary", prompt)
                self.assertIn("New saved summary", prompt)

                client.post(f"/v1/sessions/{thread_id}/messages", json={
                    "message": "Clear", "actions": [], "memories": [],
                })
                self.assertEqual(client.post(f"/v1/sessions/{thread_id}/end").status_code, 200)
                self.assertNotIn("New saved summary", fake_model.summary_messages[0].content)
                self.assertIn("Complete profile background", fake_model.summary_messages[0].content)

    def test_daily_reflection_window_is_available_to_chat_and_summary(self) -> None:
        fake_model = FakeModel()
        thread_id = str(uuid4())
        with patch("app.reflection.model.get_model", return_value=fake_model):
            with TestClient(app) as client:
                for payload in ({
                    "message": "My daily reflection",
                    "daily_reflection": {
                        "previous_completed_at": "2026-09-15T12:00:00Z",
                        "started_at": "2026-09-17T12:00:00Z",
                    },
                    "actions": [{"title": "Recent completion", "status": "completed",
                                 "due_date": "2026-09-16T00:00:00Z", "completed_at": "2026-09-16T12:00:00Z"}],
                }, {"message": "Continue reflecting"}):
                    response = client.post(f"/v1/sessions/{thread_id}/messages", json=payload)
                    self.assertEqual(response.status_code, 200)
                self.assertEqual(client.post(f"/v1/sessions/{thread_id}/end").status_code, 200)
        for history in [*fake_model.chat_messages, fake_model.summary_messages]:
            self.assertIn("Daily Reflection", history[0].content)
            self.assertIn("2026-09-15T12:00:00Z", history[0].content)
            self.assertIn("2026-09-17T12:00:00Z", history[0].content)
            self.assertIn("每类按发生时间倒序最多三条", history[0].content)
            self.assertNotIn("用户本地当天", history[0].content)

    def test_request_rejects_more_than_five_memories(self) -> None:
        with TestClient(app) as client:
            response = client.post(f"/v1/sessions/{uuid4()}/messages", json={
                "message": "Hello", "memories": [{
                    "title": "Memory", "summary": "Summary",
                    "date": "2026-09-17",
                }] * 6,
            })
        self.assertEqual(response.status_code, 422)

    def test_memory_schemas_have_no_classification(self) -> None:
        from app.reflection.schemas import MemoryContext

        self.assertEqual(set(MemoryDraft.model_fields), {"title", "summary"})
        self.assertEqual(set(MemoryContext.model_fields), {"title", "summary", "date"})

    def test_suggested_action_requires_an_explicit_deadline(self) -> None:
        with self.assertRaises(ValueError):
            SuggestedAction(title="Take the next step")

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
