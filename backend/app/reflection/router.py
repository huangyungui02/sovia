import asyncio
import json
from collections.abc import AsyncIterator

from fastapi import APIRouter, HTTPException
from fastapi.responses import StreamingResponse

from .chat import stream_chat
from .schemas import ChatRequest, SummaryRequest
from .summary import summarize


router = APIRouter(prefix="/v1/reflections", tags=["reflection"])


def encode_event(payload: dict) -> bytes:
    return (json.dumps(payload, ensure_ascii=False) + "\n").encode("utf-8")


@router.post("/chat")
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


@router.post("/summary")
async def create_summary(request: SummaryRequest) -> dict:
    try:
        return await summarize(request)
    except asyncio.CancelledError:
        raise
    except Exception as error:
        raise HTTPException(status_code=502, detail=str(error)) from error
