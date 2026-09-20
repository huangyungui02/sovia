from langchain_core.messages import HumanMessage, SystemMessage

from .. import model
from ..context import saved_context
from ..profile_policy import PROFILE_POLICY
from ..schemas import SessionSummary
from ..state import ReflectionState


SUMMARY_PROMPT = """请把这段已经由用户主动结束的反思对话，整理成一条用户日后回看时能认出自己的记忆。

要求：
- 使用与用户对话相同的语言。
- memory 的标题和摘要贴近用户在本次对话中的用词、语气和表达习惯。用户说得直接就直接，表达克制就克制，不统一润色成教练口吻、文学腔或励志文案，也不刻意添加口语词或模仿口头禅。
- memory.title 简短而具体，优先保留用户有辨识度的表达或这次最想记住的一件事，不把每次对话都提炼成抽象道理。
- memory.summary 不限定句数，总长度不超过 500 字，根据实际内容决定篇幅，不必写满。以用户自己的视角写下发生了什么、自己怎么想，以及仍在犹豫或刚想清楚的地方。跟随用户实际使用的叙述人称；用户以第一人称讲述时，记录也以第一人称写，不用“用户意识到”“你需要”等旁观分析口吻。
- 保留关键的人、事情、处境和用户自己的说法，让记录有具体来处。只整理用户表达过的内容，不把教练的问题、解释或建议写成用户已经认同的认识。
- 允许记忆停留在困惑、矛盾或没有结论的状态。保留“可能”“还没想好”等原有的不确定性，不编造情绪、动机或决定，不强行加入积极转折、成长感悟或下一步。
- 不套用“今天的反思让我发现”“比起……我更希望……”“我意识到……的重要性”等固定开头或句式；只有用户确实这样表达且适合保留时才使用。内容少时可以更短，不为凑句数重复或补写。
- actions 只提取用户已经表达出意愿或对话中自然形成的具体下一步，不要强行制造任务；可以为空。
- 每个 action 应可执行。根据用户表达的时间和行动本身需要的节奏确定 due_in_days。
- profile_patch 是可选的个人档案更新。只根据用户明确表达或对话中有充分证据的内容更新，可以完全为空或只更新部分字段。
- 如果上下文中的 task.cadence 是 oneTime，必须生成 next_task，作为用户完成当前任务后的下一个一次性 Sovia 任务。根据这次对话和已保存档案，选择一个最值得继续探索、但不要与当前任务重复的主题；title 使用与用户相同的语言，简短、具体且有吸引力；prompt 是给导师的明确任务说明，要求一次只问一个问题。不要把它写成行动清单或周期复盘。如果当前任务不是 oneTime，next_task 必须为空。
"""

SUMMARY_REQUEST = "请现在总结以上反思对话，并严格返回要求的结构化结果。"


async def summarize_node(state: ReflectionState) -> dict:
    structured_model = model.get_model().with_structured_output(SessionSummary)
    instructions = SUMMARY_PROMPT + ("" if state.get("profile") else PROFILE_POLICY) + saved_context(state)
    summary = await structured_model.ainvoke(
        [
            SystemMessage(content=instructions),
            *state["messages"],
            HumanMessage(content=SUMMARY_REQUEST),
        ]
    )
    if isinstance(summary, SessionSummary):
        payload = summary.model_dump()
    else:
        payload = SessionSummary.model_validate(summary).model_dump()
    is_one_time_task = state.get("task", {}).get("cadence") == "oneTime"
    if is_one_time_task and payload["next_task"] is None:
        raise ValueError("A completed one-time task must include next_task")
    if not is_one_time_task:
        payload["next_task"] = None
    return {"summary": payload}
