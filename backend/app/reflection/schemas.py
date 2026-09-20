from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from .profile_policy import PROFILE_FIELDS


class InputModel(BaseModel):
    model_config = ConfigDict(extra="forbid")


class ProfileContext(InputModel):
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


class ActionContext(InputModel):
    title: str
    status: Literal["active", "paused", "abandoned", "completed"]
    due_date: str
    completed_at: str | None = None
    abandoned_at: str | None = None
    cancellation_reason: str | None = None


class MemoryContext(InputModel):
    title: str
    summary: str
    date: str


class DailyReflectionContext(InputModel):
    previous_completed_at: str | None = None
    started_at: str


class TaskContext(InputModel):
    title: str
    prompt: str
    cadence: Literal["oneTime", "daily", "weekly", "monthly", "yearly"]


class MentorConfig(InputModel):
    styles: list[Literal["warm", "calm", "direct", "candid", "playful"]] = Field(
        default_factory=lambda: ["warm", "direct", "candid"]
    )
    approaches: list[Literal["explore", "clarify", "advise", "challenge"]] = Field(
        default_factory=lambda: ["explore", "challenge"]
    )
    perspectives: list[Literal[
        "systems_thinking", "stoicism", "existentialism", "behavioral_science", "acceptance_commitment",
        "attachment_theory"
    ]] = Field(default_factory=lambda: ["systems_thinking", "stoicism", "behavioral_science"])

    @model_validator(mode="after")
    def selections_are_unique(self):
        for field in ("styles", "approaches", "perspectives"):
            values = getattr(self, field)
            if len(values) != len(set(values)):
                raise ValueError(f"{field} must not contain duplicates")
        return self


class ConversationMessage(InputModel):
    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=400_000)

    @field_validator("content")
    @classmethod
    def content_is_not_blank(cls, content: str):
        if not content.strip():
            raise ValueError("message content cannot be blank")
        return content


class ReflectionRequest(InputModel):
    messages: list[ConversationMessage] = Field(min_length=1, max_length=200)
    profile: ProfileContext | None = None
    mentor: MentorConfig
    actions: list[ActionContext]
    memories: list[MemoryContext] = Field(max_length=5)
    daily_reflection: DailyReflectionContext | None = None
    task: TaskContext | None = None

    @field_validator("messages")
    @classmethod
    def messages_alternate(cls, messages: list[ConversationMessage]):
        expected_role = "user"
        for message in messages:
            if message.role != expected_role:
                raise ValueError("messages must start with user and alternate roles")
            expected_role = "assistant" if expected_role == "user" else "user"
        return messages


class ChatRequest(ReflectionRequest):
    @model_validator(mode="after")
    def ends_with_user_message(self):
        if self.messages[-1].role != "user":
            raise ValueError("chat messages must end with a user message")
        return self


class SummaryRequest(ReflectionRequest):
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
    person: list[str] = Field(
        default_factory=list,
        max_length=5,
        description="Important people or relationships, as concise canonical keywords",
    )
    subject: list[str] = Field(
        default_factory=list,
        max_length=5,
        description="Topics or domains discussed, as concise canonical keywords",
    )
    event: list[str] = Field(
        default_factory=list,
        max_length=5,
        description="Events or transitions that actually happened, as concise canonical keywords",
    )
    state: list[str] = Field(
        default_factory=list,
        max_length=5,
        description="Internal emotional or cognitive states, as concise canonical keywords",
    )
    pattern: list[str] = Field(
        default_factory=list,
        max_length=5,
        description="Psychological or behavioral mechanisms, as concise canonical keywords",
    )
    value: list[str] = Field(
        default_factory=list,
        max_length=5,
        description="Underlying values, as concise canonical keywords",
    )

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
    keywords: MemoryKeywords = Field(
        default_factory=MemoryKeywords,
        description="Hidden structured keywords used to retrieve this memory later; any category may be empty",
    )


class NextTask(BaseModel):
    title: str = Field(description="A short, inviting title for the user's next one-time guided task")
    prompt: str = Field(description="A clear instruction telling the mentor what to explore in the next task and to ask only one question at a time")


class SessionSummary(BaseModel):
    memory: MemoryDraft
    actions: list[SuggestedAction] = Field(default_factory=list, max_length=5)
    profile_patch: ProfilePatch = Field(default_factory=ProfilePatch)
    next_task: NextTask | None = None
