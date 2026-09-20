from pydantic import BaseModel, Field, field_validator, model_validator

from ..shared.schemas import ConversationRequest


class SummaryRequest(ConversationRequest):
    @model_validator(mode="after")
    def ends_with_assistant_message(self):
        if self.messages[-1].role != "assistant":
            raise ValueError("summary messages must end with an assistant message")
        return self


class ProfilePatch(BaseModel):
    about_me: str | None = Field(default=None, description="The complete revised text. Preserve anything that still applies. Use null for no change and an empty string only when the user explicitly asks to clear it.")
    life_context: str | None = Field(default=None, description="The complete revised text. Preserve anything that still applies. Use null for no change and an empty string only when the user explicitly asks to clear it.")
    current_focus_to_add: list[str] = Field(default_factory=list, max_length=5, description="New entries supported by what the user said; do not include duplicates")
    current_focus_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact text of saved entries the user corrected or that no longer apply")
    values_to_add: list[str] = Field(default_factory=list, max_length=5, description="New entries supported by what the user said; do not include duplicates")
    values_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact text of saved entries the user corrected or that no longer apply")
    goals_to_add: list[str] = Field(default_factory=list, max_length=5, description="New entries supported by what the user said; do not include duplicates")
    goals_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact text of saved entries the user corrected or that no longer apply")
    desired_changes_to_add: list[str] = Field(default_factory=list, max_length=5, description="New entries supported by what the user said; do not include duplicates")
    desired_changes_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact text of saved entries the user corrected or that no longer apply")
    tensions_to_add: list[str] = Field(default_factory=list, max_length=5, description="New entries supported by what the user said; do not include duplicates")
    tensions_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact text of saved entries the user corrected or that no longer apply")
    patterns_to_add: list[str] = Field(default_factory=list, max_length=5, description="New entries supported by what the user said; do not include duplicates")
    patterns_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact text of saved entries the user corrected or that no longer apply")
    strengths_to_add: list[str] = Field(default_factory=list, max_length=5, description="New entries supported by what the user said; do not include duplicates")
    strengths_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact text of saved entries the user corrected or that no longer apply")
    challenges_to_add: list[str] = Field(default_factory=list, max_length=5, description="New entries supported by what the user said; do not include duplicates")
    challenges_to_remove: list[str] = Field(default_factory=list, max_length=5, description="Exact text of saved entries the user corrected or that no longer apply")


class SuggestedAction(BaseModel):
    title: str = Field(description="A specific, achievable next step")
    due_in_days: int = Field(
        ge=0,
        le=365,
        description="The number of calendar days, in the user's local time zone, from today to a realistic deadline based on the timing they gave and the nature of the action",
    )


class MemoryKeywords(BaseModel):
    person: list[str] = Field(default_factory=list, max_length=5, description="Important people or relationships, as concise canonical keywords")
    subject: list[str] = Field(default_factory=list, max_length=5, description="Topics or domains discussed, as concise canonical keywords")
    event: list[str] = Field(default_factory=list, max_length=5, description="Events or transitions that actually happened, as concise canonical keywords")
    state: list[str] = Field(default_factory=list, max_length=5, description="Internal emotional or cognitive states, as concise canonical keywords")
    pattern: list[str] = Field(default_factory=list, max_length=5, description="Psychological or behavioral mechanisms, as concise canonical keywords")
    value: list[str] = Field(default_factory=list, max_length=5, description="Underlying values, as concise canonical keywords")

    @field_validator("person", "subject", "event", "state", "pattern", "value", mode="before")
    @classmethod
    def normalize_keywords(cls, values):
        if not isinstance(values, list):
            return values
        result: list[str] = []
        seen: set[str] = set()
        for raw_value in values:
            if not isinstance(raw_value, str):
                result.append(raw_value)
                continue
            value = " ".join(raw_value.split())
            key = value.casefold()
            if value and key not in seen:
                seen.add(key)
                result.append(value)
        return result


class MemoryDraft(BaseModel):
    title: str = Field(description="A short, specific title in the user's own language and tone; avoid generic lessons and motivational slogans")
    summary: str = Field(max_length=500, description="A personal record of no more than 500 characters, with no required sentence count. Use only as much space as the content needs. Preserve the user's voice, point of view, concrete context, and uncertainty. Include only ideas supported by what the user said, without forcing an insight, conclusion, or piece of advice.")
    keywords: MemoryKeywords = Field(default_factory=MemoryKeywords, description="Hidden structured keywords used to retrieve this memory later; any category may be empty")


class NextTask(BaseModel):
    title: str = Field(description="A short, inviting title for the user's next one-time guided task")
    prompt: str = Field(description="A clear instruction telling the mentor what to explore in the next task and to ask only one question at a time")


class SessionSummary(BaseModel):
    memory: MemoryDraft
    actions: list[SuggestedAction] = Field(default_factory=list, max_length=5)
    profile_patch: ProfilePatch = Field(default_factory=ProfilePatch)
    next_task: NextTask | None = None
