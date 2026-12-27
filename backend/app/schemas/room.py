from datetime import datetime
from enum import StrEnum
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator


class RoomType(StrEnum):
    LIVE = "live"
    AUDIO_CALL = "audio_call"
    VIDEO_CALL = "video_call"
    GROUP_CALL = "group_call"


class ParticipantRole(StrEnum):
    HOST = "host"
    SPEAKER = "speaker"
    VIEWER = "viewer"


class RoomCreate(BaseModel):
    room_type: RoomType
    title: str = Field(min_length=1, max_length=120)

    @field_validator("title")
    @classmethod
    def strip_title(cls, title: str) -> str:
        title = title.strip()
        if not title:
            raise ValueError("Title must not be blank")
        return title


class RoomResponse(BaseModel):
    id: UUID
    room_name: str
    room_type: RoomType
    title: str
    host_id: UUID
    is_active: bool
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class LiveKitTokenRequest(BaseModel):
    room_id: UUID
    role: ParticipantRole


class LiveKitTokenResponse(BaseModel):
    token: str
    room_name: str
    role: ParticipantRole
