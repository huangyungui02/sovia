from typing import Annotated, Literal

from langchain_core.messages import AnyMessage, HumanMessage
from langgraph.graph import add_messages
from typing_extensions import TypedDict

from .schemas import ActionContext, DailyReflectionContext, MemoryContext, MentorConfig, ProfileContext, TaskContext


class ReflectionState(TypedDict, total=False):
    messages: Annotated[list[AnyMessage], add_messages]
    operation: Literal["chat", "summarize"]
    summary: dict
    profile: dict | None
    actions: list[dict]
    memories: list[dict]
    daily_reflection: dict
    task: dict
    mentor: dict


def chat_input(
    message: str,
    mentor: MentorConfig,
    actions: list[ActionContext],
    memories: list[MemoryContext],
    profile: ProfileContext | None = None,
    daily_reflection: DailyReflectionContext | None = None,
    task: TaskContext | None = None,
) -> ReflectionState:
    result: ReflectionState = {
        "operation": "chat",
        "messages": [HumanMessage(content=message)],
        "mentor": mentor.model_dump(),
        "actions": [action.model_dump() for action in actions],
        "memories": [memory.model_dump() for memory in memories],
    }
    if profile is not None:
        result["profile"] = profile.model_dump()
    if daily_reflection is not None:
        result["daily_reflection"] = daily_reflection.model_dump()
    if task is not None:
        result["task"] = task.model_dump()
    return result


def summary_input() -> ReflectionState:
    return {"operation": "summarize"}
