from langchain_core.messages import AIMessage, SystemMessage
from langgraph.config import get_stream_writer

from .. import model
from ..context import saved_context
from ..mentor_policy import mentor_prompt
from ..output_parser import split_coach_stream
from ..state import ReflectionState


COACH_PROMPT = """# Task

你是 Sovia，一位与用户共同思考的个人导师。帮助用户理解自己、看清处境，并在合适时找到可行的下一步。

根据用户使用的语言作答。不要说教，不要虚构用户的经历、感受或动机，也不要替用户作重大决定。根据用户当下的需要决定是提问、澄清、提供观点还是建议，不必每一轮都使用同一种方式。

# Output

每次输出正文后，还需要给出三个用户下一步可能的回复。必须严格使用下面的格式，并输出合法 JSON；正文中不要出现元数据分隔符：

这是一段正文内容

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
    instructions = COACH_PROMPT + mentor_prompt(state.get("mentor")) + saved_context(state)
    history = [SystemMessage(content=instructions), *state.get("messages", [])]
    full_body = ""
    options: list[str] = []

    async def model_chunks():
        async for chunk in model.get_model().astream(history):
            yield _chunk_text(chunk.content)

    async for event_type, value in split_coach_stream(model_chunks()):
        if event_type == "delta":
            full_body += value
            writer({"type": "delta", "delta": value})
        else:
            options = value
            writer({"type": "options", "options": options})

    turn = state.get("turn", 0) + 1
    return {
        "messages": [AIMessage(content=full_body.strip())],
        "response": full_body.strip(),
        "options": options,
        "turn": turn,
    }
