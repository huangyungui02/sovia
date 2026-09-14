from typing import Literal

from langgraph.checkpoint.memory import InMemorySaver
from langgraph.graph import END, START, StateGraph
from langgraph.types import RetryPolicy

from .nodes import chat_node, summarize_node
from .state import ReflectionState


def route_operation(state: ReflectionState) -> Literal["chat", "summarize"]:
    return state.get("operation", "chat")


builder = StateGraph(ReflectionState)
builder.add_node("chat", chat_node)
builder.add_node(
    "summarize",
    summarize_node,
    retry_policy=RetryPolicy(max_attempts=3, initial_interval=0.5),
)
builder.add_conditional_edges(START, route_operation, ["chat", "summarize"])
builder.add_edge("chat", END)
builder.add_edge("summarize", END)

reflection_graph = builder.compile(checkpointer=InMemorySaver())
