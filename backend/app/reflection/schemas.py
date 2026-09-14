from typing import Literal

from pydantic import BaseModel, Field


class MessageRequest(BaseModel):
    message: str = Field(min_length=1, max_length=8_000)


class SuggestedAction(BaseModel):
    title: str = Field(description="A specific, achievable next step")
    category: str = Field(description="A short category such as Career or Personal")
    tag: str = Field(default="", description="An optional second short tag")
    due_in_days: int = Field(default=7, ge=0, le=365)


class MemoryDraft(BaseModel):
    title: str = Field(description="A concise insight written in the user's voice")
    summary: str = Field(description="A brief summary of the reflection")
    category: Literal["Insights", "Decisions", "Turning Points"] = "Insights"


class SessionSummary(BaseModel):
    title: str = Field(description="A short title for the completed session")
    summary: str = Field(description="Two or three sentences summarizing the conversation")
    memory: MemoryDraft
    actions: list[SuggestedAction] = Field(default_factory=list, max_length=5)
