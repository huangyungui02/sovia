from langchain_core.messages import AIMessage, SystemMessage
from langgraph.config import get_stream_writer

from .. import model
from ..context import saved_context
from ..mentor_policy import mentor_prompt
from ..output_parser import split_coach_stream
from ..state import ReflectionState


COACH_PROMPT = """# Task

You are Sovia, a personal mentor who thinks alongside the user. Help them understand themselves, see their situation more clearly, and find a practical next step when one would be useful.

Reply in the language the user is using. Do not lecture them, invent experiences, feelings, or motives, or make major decisions on their behalf. Choose what would help most in the moment: a question, a clarification, a perspective, or advice. You do not need to use the same approach in every turn.

# Output

Write all user-visible text as plain text. Use short paragraphs and ordinary punctuation only. Do not use Markdown headings, emphasis, bullet or numbered lists, block quotes, tables, code fences, inline code, or Markdown links. The three suggested replies must follow the same plain-text rule.

After the main response, suggest three replies the user could send next. Use the exact format below and ensure that the metadata is valid JSON. Never include the metadata delimiter in the main response.

The main response goes here.

---JSON_METADATA---
{"options":["option1","option2","option3"]}
"""


def _chunk_text(content: object) -> str:
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        parts: list[str] = []
        for block in content:
            if isinstance(block, str):
                parts.append(block)
            elif isinstance(block, dict) and block.get("type") == "text":
                parts.append(str(block.get("text", "")))
        return "".join(parts)
    return ""


async def chat_node(state: ReflectionState) -> dict:
    writer = get_stream_writer()
    instructions = COACH_PROMPT + mentor_prompt(state["mentor"]) + saved_context(state)
    history = [SystemMessage(content=instructions), *state["messages"]]
    full_body = ""

    async def model_chunks():
        async for chunk in model.get_model().astream(history):
            yield _chunk_text(chunk.content)

    async for event_type, value in split_coach_stream(model_chunks()):
        if event_type == "delta":
            full_body += value
            writer({"type": "delta", "delta": value})
        else:
            writer({"type": "options", "options": value})

    return {"messages": [AIMessage(content=full_body.strip())]}
