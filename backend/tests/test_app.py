import json
import unittest
from unittest.mock import patch
from uuid import uuid4

from fastapi.testclient import TestClient
from langchain_core.messages import AIMessageChunk, HumanMessage

from app.reflection.schemas import MemoryDraft, SessionSummary, SuggestedAction
from main import app


class FakeStructuredModel:
    async def ainvoke(self, messages):
        if not isinstance(messages[-1], HumanMessage):
            raise AssertionError("Summary requests must end with a human message")
        return SessionSummary(
            title="A clear decision",
            summary="The user examined a real tradeoff.",
            memory=MemoryDraft(
                title="I value agency",
                summary="Agency matters.",
                category="Insights",
            ),
            actions=[
                SuggestedAction(
                    title="Write down the tradeoff",
                    due_in_days=2,
                )
            ],
        )


class FakeModel:
    async def astream(self, messages):
        chunks = [
            "What evidence supports that?",
            "\n\n---JSON_",
            'METADATA---\n{"options":["A","B","C"]}',
        ]
        for chunk in chunks:
            yield AIMessageChunk(content=chunk)

    def with_structured_output(self, schema):
        return FakeStructuredModel()


class AppTests(unittest.TestCase):
    def test_chat_stream_and_summary_share_thread_state(self) -> None:
        thread_id = str(uuid4())
        with patch("app.reflection.model.get_model", return_value=FakeModel()):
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
                self.assertEqual(summary.json()["actions"][0]["due_in_days"], 2)
                self.assertEqual(
                    set(summary.json()["actions"][0]),
                    {"title", "due_in_days"},
                )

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
