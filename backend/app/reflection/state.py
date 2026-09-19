from typing import Annotated, Literal

from langchain_core.messages import AnyMessage, HumanMessage
from langgraph.graph import add_messages
from typing_extensions import TypedDict

from .schemas import ActionContext, DailyReflectionContext, MemoryContext, MentorConfig, ProfileContext


class ReflectionState(TypedDict, total=False):
    messages: Annotated[list[AnyMessage], add_messages]
    operation: Literal["chat", "summarize"]
    response: str
    options: list[str]
    turn: int
    summary: dict
    profile: dict | None
    actions: list[dict]
    memories: list[dict]
    daily_reflection: dict
    onboarding: bool
    mentor: dict


def chat_input(
    message: str,
    profile: ProfileContext | None = None,
    mentor: MentorConfig | None = None,
    onboarding: bool = False,
    actions: list[ActionContext] | None = None,
    memories: list[MemoryContext] | None = None,
    daily_reflection: DailyReflectionContext | None = None,
) -> ReflectionState:
    result: ReflectionState = {"operation": "chat", "messages": [HumanMessage(content=message)]}
    if profile is not None:
        result["profile"] = profile.model_dump()
    if mentor is not None:
        result["mentor"] = mentor.model_dump()
    if onboarding:
        result["onboarding"] = True
    if actions is not None:
        result["actions"] = [action.model_dump() for action in actions]
    if memories is not None:
        result["memories"] = [memory.model_dump() for memory in memories]
    if daily_reflection is not None:
        result["daily_reflection"] = daily_reflection.model_dump()
    return result


def summary_input() -> ReflectionState:
    return {"operation": "summarize"}
