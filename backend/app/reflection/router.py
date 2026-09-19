import asyncio
import json
from collections import defaultdict
from collections.abc import AsyncIterator

from fastapi import APIRouter, HTTPException
from fastapi.responses import StreamingResponse

from .graph import reflection_graph
from .schemas import MessageRequest
from .state import chat_input, summary_input


router = APIRouter(prefix="/v1/sessions", tags=["reflection"])
_thread_locks: defaultdict[str, asyncio.Lock] = defaultdict(asyncio.Lock)


def encode_event(payload: dict) -> bytes:
    return (json.dumps(payload, ensure_ascii=False) + "\n").encode("utf-8")


def graph_config(thread_id: str) -> dict:
    return {"configurable": {"thread_id": thread_id}}


@router.post("/{thread_id}/messages")
async def create_message(thread_id: str, request: MessageRequest) -> StreamingResponse:
    message = request.message.strip()
    if not message:
        raise HTTPException(status_code=422, detail="message cannot be blank")

    async def events() -> AsyncIterator[bytes]:
        async with _thread_locks[thread_id]:
            try:
                yield encode_event({"type": "start"})
                final_turn = 0
                async for part in reflection_graph.astream(
                    chat_input(
                        message, profile=request.profile, mentor=request.mentor, onboarding=request.onboarding,
                        actions=request.actions, memories=request.memories,
                        daily_reflection=request.daily_reflection,
                    ),
                    graph_config(thread_id),
                    stream_mode=["custom", "updates"],
                    version="v2",
                ):
                    if part["type"] == "custom":
                        yield encode_event(part["data"])
                    elif part["type"] == "updates":
                        chat_update = part["data"].get("chat", {})
                        final_turn = chat_update.get("turn", final_turn)
                yield encode_event({"type": "done", "step": final_turn})
            except asyncio.CancelledError:
                raise
            except Exception as error:
                yield encode_event({"type": "error", "message": str(error)})

    return StreamingResponse(events(), media_type="application/x-ndjson")


@router.post("/{thread_id}/end")
async def end_session(thread_id: str) -> dict:
    async with _thread_locks[thread_id]:
        snapshot = await reflection_graph.aget_state(graph_config(thread_id))
        if not snapshot.values.get("messages"):
            raise HTTPException(status_code=404, detail="session not found")
        try:
            result = await reflection_graph.ainvoke(
                summary_input(),
                graph_config(thread_id),
            )
            return result["summary"]
        except Exception as error:
            raise HTTPException(status_code=502, detail=str(error)) from error
