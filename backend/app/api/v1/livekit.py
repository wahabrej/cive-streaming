from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.v1.auth import get_current_user
from app.db.database import get_session
from app.db.models import Room, RoomParticipant, User
from app.schemas.room import (
    LiveKitTokenRequest,
    LiveKitTokenResponse,
    ParticipantRole,
    RoomType,
)
from app.services.livekit_service import LiveKitService

router = APIRouter(prefix="/livekit", tags=["livekit"])
_session_dependency = Annotated[AsyncSession, Depends(get_session)]
_user_dependency = Annotated[User, Depends(get_current_user)]


@router.post("/token", response_model=LiveKitTokenResponse)
async def issue_token(
    request: LiveKitTokenRequest,
    session: _session_dependency,
    user: _user_dependency,
) -> LiveKitTokenResponse:
    room = await session.get(Room, request.room_id)
    if room is None or not room.is_active:
        raise HTTPException(status_code=404, detail="Room not found or has ended")

    participant = await session.scalar(
        select(RoomParticipant).where(
            RoomParticipant.room_id == room.id,
            RoomParticipant.user_id == user.id,
            RoomParticipant.left_at.is_(None),
        )
    )
    if participant is None or participant.role != request.role.value:
        raise HTTPException(status_code=403, detail="You are not a participant")
    if request.role == ParticipantRole.VIEWER and room.room_type != RoomType.LIVE:
        raise HTTPException(status_code=403, detail="Viewer role is only valid for lives")
    if request.role == ParticipantRole.SPEAKER and room.room_type == RoomType.LIVE:
        raise HTTPException(status_code=403, detail="Live viewers cannot publish")

    service = LiveKitService()
    token = service.create_token(
        room_name=room.room_name,
        user_id=user.id,
        can_publish=request.role != ParticipantRole.VIEWER,
    )
    return LiveKitTokenResponse(
        token=token,
        room_name=room.room_name,
        role=request.role,
    )
