import asyncio
import json
from collections.abc import AsyncIterator

from fastapi import APIRouter
from fastapi.responses import StreamingResponse

from .schemas import ChatRequest
from .service import stream_chat


router = APIRouter(prefix="/v1/chat", tags=["chat"])


def encode_event(payload: dict) -> bytes:
    return (json.dumps(payload, ensure_ascii=False) + "\n").encode("utf-8")


@router.post("")
async def create_message(request: ChatRequest) -> StreamingResponse:
    async def events() -> AsyncIterator[bytes]:
        try:
            async for event in stream_chat(request):
                yield encode_event(event)
        except asyncio.CancelledError:
            raise
        except Exception as error:
            yield encode_event({"type": "error", "message": str(error)})

    return StreamingResponse(events(), media_type="application/x-ndjson")
