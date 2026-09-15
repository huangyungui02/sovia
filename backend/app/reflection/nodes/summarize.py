from langchain_core.messages import HumanMessage, SystemMessage

from .. import model
from ..schemas import SessionSummary
from ..state import ReflectionState


SUMMARY_PROMPT = """你是一名克制、准确的人生教练。请总结这段已经由用户主动结束的反思对话。

要求：
- 使用与用户对话相同的语言。
- 标题简短，summary 只保留真正重要的张力、假设与新认识。
- memory 应是一条值得未来回看的洞察，避免泛泛而谈。
- actions 只提取用户已经表达出意愿或对话中自然形成的具体下一步，不要强行制造任务；可以为空。
- 每个 action 应可执行，默认在 7 天内完成，并提供简短分类。
"""

SUMMARY_REQUEST = "请现在总结以上反思对话，并严格返回要求的结构化结果。"


async def summarize_node(state: ReflectionState) -> dict:
    structured_model = model.get_model().with_structured_output(SessionSummary)
    summary = await structured_model.ainvoke(
        [
            SystemMessage(content=SUMMARY_PROMPT),
            *state.get("messages", []),
            HumanMessage(content=SUMMARY_REQUEST),
        ]
    )
    if isinstance(summary, SessionSummary):
        payload = summary.model_dump()
    else:
        payload = SessionSummary.model_validate(summary).model_dump()
    return {"summary": payload}
