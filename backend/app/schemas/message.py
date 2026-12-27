from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator


class MessageCreate(BaseModel):
    body: str = Field(min_length=1, max_length=2000)

    @field_validator("body")
    @classmethod
    def strip_body(cls, body: str) -> str:
        body = body.strip()
        if not body:
            raise ValueError("Message must not be blank")
        return body


class MessageResponse(BaseModel):
    id: UUID
    room_id: UUID
    user_id: UUID
    email: str
    body: str
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)
