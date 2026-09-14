from typing import Annotated, Literal

from langchain_core.messages import AnyMessage, HumanMessage
from langgraph.graph import add_messages
from typing_extensions import TypedDict


class ReflectionState(TypedDict, total=False):
    messages: Annotated[list[AnyMessage], add_messages]
    operation: Literal["chat", "summarize"]
    response: str
    options: list[str]
    turn: int
    summary: dict


def chat_input(message: str) -> ReflectionState:
    return {"operation": "chat", "messages": [HumanMessage(content=message)]}


def summary_input() -> ReflectionState:
    return {"operation": "summarize"}
