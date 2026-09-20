"""Input contracts shared by chat and summarization."""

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


class CheckInContext(InputModel):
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


class ConversationRequest(InputModel):
    messages: list[ConversationMessage] = Field(min_length=1, max_length=200)
    profile: ProfileContext | None = None
    mentor: MentorConfig
    actions: list[ActionContext]
    memories: list[MemoryContext] = Field(max_length=5)
    daily_reflection: CheckInContext | None = None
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
