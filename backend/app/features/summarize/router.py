import asyncio

from fastapi import APIRouter, HTTPException

from .schemas import SummaryRequest
from .service import summarize


router = APIRouter(prefix="/v1/summary", tags=["summarize"])


@router.post("")
async def create_summary(request: SummaryRequest) -> dict:
    try:
        return await summarize(request)
    except asyncio.CancelledError:
        raise
    except Exception as error:
        raise HTTPException(status_code=502, detail=str(error)) from error
