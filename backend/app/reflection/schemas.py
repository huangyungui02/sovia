from typing import Literal

from pydantic import BaseModel, Field


class ProfileContext(BaseModel):
    biography: str = ""
    chapter: str = ""
    chapter_detail: str = ""
    matters: list[str] = Field(default_factory=list)
    goals: list[str] = Field(default_factory=list)
    patterns: list[str] = Field(default_factory=list)
    strengths: list[str] = Field(default_factory=list)
    challenges: list[str] = Field(default_factory=list)
    tensions: list[str] = Field(default_factory=list)


class ActionContext(BaseModel):
    title: str
    status: Literal["active", "paused", "abandoned", "completed"]
    due_date: str
    completed_at: str | None = None
    abandoned_at: str | None = None
    cancellation_reason: str | None = None


class MemoryContext(BaseModel):
    title: str
    summary: str
    date: str
    category: Literal["Self", "Insight", "Connection"]


class DailyReflectionContext(BaseModel):
    previous_completed_at: str | None = None
    started_at: str


class MessageRequest(BaseModel):
    message: str = Field(min_length=1, max_length=8_000)
    profile: ProfileContext | None = None
    actions: list[ActionContext] | None = None
    memories: list[MemoryContext] | None = Field(default=None, max_length=5)
    daily_reflection: DailyReflectionContext | None = None
    onboarding: bool = False


class ProfilePatch(BaseModel):
    biography: str | None = Field(default=None, description="Only if the user clearly described who they are")
    chapter: str | None = Field(default=None, description="A short current-chapter title, only if supported")
    chapter_detail: str | None = Field(default=None, description="What the user is currently doing, only if supported")
    matters_to_add: list[str] = Field(default_factory=list, max_length=5)
    goals_to_add: list[str] = Field(default_factory=list, max_length=5)
    patterns_to_add: list[str] = Field(default_factory=list, max_length=5)
    strengths_to_add: list[str] = Field(default_factory=list, max_length=5)
    challenges_to_add: list[str] = Field(default_factory=list, max_length=5)
    tensions_to_add: list[str] = Field(default_factory=list, max_length=5)


class SuggestedAction(BaseModel):
    title: str = Field(description="A specific, achievable next step")
    due_in_days: int = Field(default=7, ge=0, le=365)


class MemoryDraft(BaseModel):
    title: str = Field(description="A concise reflection title written in the user's voice")
    summary: str = Field(description="A brief summary of the reflection")
    category: Literal["Self", "Insight", "Connection"] = Field(
        description="Classify the central theme: Self for identity, values, desires, or personal patterns; Insight for a new realization or decision; Connection for relationships and interactions with others"
    )


class SessionSummary(BaseModel):
    title: str = Field(description="A short title for the completed session")
    summary: str = Field(description="Two or three sentences summarizing the conversation")
    memory: MemoryDraft
    actions: list[SuggestedAction] = Field(default_factory=list, max_length=5)
    profile_patch: ProfilePatch = Field(default_factory=ProfilePatch)
