from pydantic import model_validator

from ..shared.schemas import ConversationRequest


class ChatRequest(ConversationRequest):
    @model_validator(mode="after")
    def ends_with_user_message(self):
        if self.messages[-1].role != "user":
            raise ValueError("chat messages must end with a user message")
        return self
