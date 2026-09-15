from typing import Annotated, Literal

from langchain_core.messages import AnyMessage, HumanMessage
from langgraph.graph import add_messages
from typing_extensions import TypedDict

from .schemas import ProfileContext


class ReflectionState(TypedDict, total=False):
    messages: Annotated[list[AnyMessage], add_messages]
    operation: Literal["chat", "summarize"]
    response: str
    options: list[str]
    turn: int
    summary: dict
    profile: dict | None
    onboarding: bool


def chat_input(
    message: str,
    profile: ProfileContext | None = None,
    onboarding: bool = False,
) -> ReflectionState:
    result: ReflectionState = {"operation": "chat", "messages": [HumanMessage(content=message)]}
    if profile is not None:
        result["profile"] = profile.model_dump()
    if onboarding:
        result["onboarding"] = True
    return result


def summary_input() -> ReflectionState:
    return {"operation": "summarize"}
