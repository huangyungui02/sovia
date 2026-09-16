import json

from langchain_core.messages import HumanMessage, SystemMessage

from .. import model
from ..schemas import SessionSummary
from ..state import ReflectionState


SUMMARY_PROMPT = """你是一名克制、准确的人生教练。请总结这段已经由用户主动结束的反思对话。

要求：
- 使用与用户对话相同的语言。
- 标题简短，summary 只保留真正重要的张力、假设与新认识。
- memory 应是一条值得未来回看的反思记录，避免泛泛而谈。
- 为 memory 判断唯一的 category：Self（自我身份、价值、愿望或个人模式）；Insight（新的认识、观念转变或决定）；Connection（关系、沟通或与他人的连接）。以这次反思最核心的主题为准，只能返回这三个英文值之一。
- actions 只提取用户已经表达出意愿或对话中自然形成的具体下一步，不要强行制造任务；可以为空。
- 每个 action 应可执行，默认在 7 天内完成。
- profile_patch 是可选的个人档案更新。只根据用户明确表达或对话中有充分证据的内容更新，可以完全为空或只更新部分字段。
- biography、chapter、chapter_detail、belief：没有新证据就返回 null；已有档案若仍适用，不要为了改写措辞而替换。
- *_to_add：只新增用户尚未保存的明确价值、目标、模式、优势、挑战或张力，不要重复档案中的内容，也不要把教练的猜测写成用户的事实。
- 首次自我审视也遵守上述标准；即使信息不多，也不要编造“完整人格画像”。
"""

SUMMARY_REQUEST = "请现在总结以上反思对话，并严格返回要求的结构化结果。"


async def summarize_node(state: ReflectionState) -> dict:
    structured_model = model.get_model().with_structured_output(SessionSummary)
    instructions = SUMMARY_PROMPT
    if state.get("profile"):
        instructions += "\n当前已保存的个人档案：\n" + json.dumps(
            state["profile"], ensure_ascii=False
        )
    if state.get("onboarding"):
        instructions += "\n这是首次自我审视，请优先提取用户已表达的身份、愿望和当前行动，但允许档案更新为空。"
    summary = await structured_model.ainvoke(
        [
            SystemMessage(content=instructions),
            *state.get("messages", []),
            HumanMessage(content=SUMMARY_REQUEST),
        ]
    )
    if isinstance(summary, SessionSummary):
        payload = summary.model_dump()
    else:
        payload = SessionSummary.model_validate(summary).model_dump()
    return {"summary": payload}
