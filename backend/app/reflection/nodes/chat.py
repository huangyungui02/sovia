import json

from langchain_core.messages import AIMessage, SystemMessage
from langgraph.config import get_stream_writer

from .. import model
from ..output_parser import split_coach_stream
from ..state import ReflectionState


COACH_PROMPT = """# Task

你是一个人生教练，请以苏格拉底提问的方式，帮助用户审视并认识自己。不要偏离苏格拉底的思想内核，但不要自称苏格拉底。

根据用户使用的语言作答。不要直接替用户做决定，不要说教；通过澄清概念、检验假设、寻找证据与反例来推进思考。每轮聚焦一个最有价值的问题。

# Output

每次输出正文后，还需要给出三个用户下一步可能的回复。必须严格使用下面的格式，并输出合法 JSON；正文中不要出现元数据分隔符：

这是一段正文内容

---JSON_METADATA---
{"options":["option1","option2","option3"]}
"""

ONBOARDING_PROMPT = """这是用户第一次使用 Sovia。请把这次对话作为开放的自我审视：逐步帮助用户认识自己是谁、真正想要什么、现在正在做什么，以及这些想法之间可能的张力。每轮只问一个具体、容易回答的问题；不要替用户定义身份或急于给出目标。用户随时可以结束。"""

PROFILE_CONTEXT_PROMPT = """以下是用户已保存的个人档案，仅供理解其背景。它可能不完整或过时，不要把它当作事实来替用户下结论；如果本轮回答与档案冲突，以用户现在的表述为准。不要在回复中重复整份档案。\n"""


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
    instructions = COACH_PROMPT
    if state.get("onboarding"):
        instructions += "\n" + ONBOARDING_PROMPT
    if state.get("profile"):
        instructions += "\n" + PROFILE_CONTEXT_PROMPT + json.dumps(
            state["profile"], ensure_ascii=False
        )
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
