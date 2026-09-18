from typing import Literal

from pydantic import BaseModel, Field

from .profile_policy import PROFILE_FIELDS


class ProfileContext(BaseModel):
    about_me: str = Field(default="", description=PROFILE_FIELDS["about_me"])
    life_context: str = Field(default="", description=PROFILE_FIELDS["life_context"])
    current_focus: list[str] = Field(default_factory=list, description=PROFILE_FIELDS["current_focus"])
    values: list[str] = Field(default_factory=list, description=PROFILE_FIELDS["values"])
    goals: list[str] = Field(default_factory=list, description=PROFILE_FIELDS["goals"])
    desired_changes: list[str] = Field(default_factory=list, description=PROFILE_FIELDS["desired_changes"])
    tensions: list[str] = Field(default_factory=list, description=PROFILE_FIELDS["tensions"])
    patterns: list[str] = Field(default_factory=list, description=PROFILE_FIELDS["patterns"])
    strengths: list[str] = Field(default_factory=list, description=PROFILE_FIELDS["strengths"])
    challenges: list[str] = Field(default_factory=list, description=PROFILE_FIELDS["challenges"])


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
    about_me: str | None = Field(default=None, description="Full revised text preserving applicable content; null unchanged; empty only for explicit clearing")
    life_context: str | None = Field(default=None, description="Full revised text preserving applicable content; null unchanged; empty only for explicit clearing")
    current_focus_to_add: list[str] = Field(default_factory=list, max_length=5, description="New user-supported entries; no duplicates")
    current_focus_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact saved entries explicitly corrected or no longer applicable")
    values_to_add: list[str] = Field(default_factory=list, max_length=5, description="New user-supported entries; no duplicates")
    values_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact saved entries explicitly corrected or no longer applicable")
    goals_to_add: list[str] = Field(default_factory=list, max_length=5, description="New user-supported entries; no duplicates")
    goals_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact saved entries explicitly corrected or no longer applicable")
    desired_changes_to_add: list[str] = Field(default_factory=list, max_length=5, description="New user-supported entries; no duplicates")
    desired_changes_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact saved entries explicitly corrected or no longer applicable")
    tensions_to_add: list[str] = Field(default_factory=list, max_length=5, description="New user-supported entries; no duplicates")
    tensions_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact saved entries explicitly corrected or no longer applicable")
    patterns_to_add: list[str] = Field(default_factory=list, max_length=5, description="New user-supported entries; no duplicates")
    patterns_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact saved entries explicitly corrected or no longer applicable")
    strengths_to_add: list[str] = Field(default_factory=list, max_length=5, description="New user-supported entries; no duplicates")
    strengths_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact saved entries explicitly corrected or no longer applicable")
    challenges_to_add: list[str] = Field(default_factory=list, max_length=5, description="New user-supported entries; no duplicates")
    challenges_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact saved entries explicitly corrected or no longer applicable")


class SuggestedAction(BaseModel):
    title: str = Field(description="A specific, achievable next step")
    due_in_days: int = Field(default=7, ge=0, le=365)


class MemoryDraft(BaseModel):
    title: str = Field(description="A concise reflection title written in the user's voice")
    summary: str = Field(description="Two or three sentences capturing the reflection's important tensions, assumptions, and new insights")
    category: Literal["Self", "Insight", "Connection"] = Field(
        description="Classify the central theme: Self for identity, values, desires, or personal patterns; Insight for a new realization or decision; Connection for relationships and interactions with others"
    )


class SessionSummary(BaseModel):
    memory: MemoryDraft
    actions: list[SuggestedAction] = Field(default_factory=list, max_length=5)
    profile_patch: ProfilePatch = Field(default_factory=ProfilePatch)
