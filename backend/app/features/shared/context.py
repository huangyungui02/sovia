"""Build the saved context shared by chat and summarization."""

import json

from .profile_policy import PROFILE_POLICY
from .schemas import ConversationRequest


def saved_context(request: ConversationRequest) -> str:
    context = ""
    task = request.task
    if task:
        context += "\nThe user is currently working through the following Sovia task. Guide the conversation naturally toward its goal, ask only one question at a time, and do not repeat the task instructions verbatim:\n"
        context += json.dumps(task.model_dump(), ensure_ascii=False)
    daily = request.daily_reflection
    if daily:
        context += "\nThis is the user's recurring Check-in. The device provides two timestamps: previous_completed_at is when the last Check-in was completed and saved, and started_at is when this one began. If previous_completed_at is null, this is the user's first Check-in. Explore what happened during this period, what the user did, and how they have been doing. Ask one question at a time, and do not turn the Check-in into an interrogation or a compliance exercise:\n"
        context += json.dumps(daily.model_dump(), ensure_ascii=False)
    if request.profile:
        context += PROFILE_POLICY + "\nThe user's current saved profile appears below. Draw on it only when it is relevant. If it conflicts with what the user says in this conversation, treat the user's current account as authoritative:\n"
        context += json.dumps(request.profile.model_dump(), ensure_ascii=False)
    if request.actions:
        if daily:
            context += "\nRelevant actions are listed below. They include up to three active actions with the nearest due dates when this Check-in began. They also include up to three completed, paused, and abandoned actions in each category, ordered from most to least recent, from the period between the last completed Check-in and the start of this one. For a first Check-in, the same limits apply across the user's full history.\n"
        else:
            context += "\nRelevant actions are listed below. They include up to three active actions with the nearest due dates, along with actions completed, paused, or abandoned today in the user's local time zone.\n"
        context += "Here, paused means that the due date has passed; it does not mean the user chose to give up. Mention these actions only when they are relevant to the conversation. Do not pressure the user, draw conclusions about their character from an action's status, or suggest an action that is already saved:\n"
        context += json.dumps([action.model_dump() for action in request.actions], ensure_ascii=False)
    if request.memories:
        if daily:
            context += "\nThe summaries below come from the period between the last completed Check-in, including memories saved at that time, and the start of this one. For a first Check-in, they may come from the user's full history. No more than five are included, ordered from most to least recent.\n"
        context += "\nBelow are up to five recent conversation summaries; the original conversations are not included. Use them only as background. They are not new evidence from the current conversation, so do not present them as fresh discoveries or use them to propose the same profile update again:\n"
        context += json.dumps([memory.model_dump() for memory in request.memories], ensure_ascii=False)
    return context
