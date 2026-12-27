from datetime import UTC, datetime
from typing import Annotated
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, HTTPException, Response, status
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.v1.auth import get_current_user
from app.db.database import get_session
from app.db.models import Room, RoomParticipant, User
from app.schemas.room import (
    ParticipantRole,
    RoomCreate,
    RoomResponse,
    RoomType,
)
from app.services.livekit_service import LiveKitService, LiveKitServiceError

router = APIRouter(prefix="/rooms", tags=["rooms"])
_session_dependency = Annotated[AsyncSession, Depends(get_session)]
_user_dependency = Annotated[User, Depends(get_current_user)]


@router.post("", response_model=RoomResponse, status_code=status.HTTP_201_CREATED)
async def create_room(
    request: RoomCreate,
    session: _session_dependency,
    user: _user_dependency,
) -> RoomResponse:
    room_id = uuid4()
    room = Room(
        id=room_id,
        room_name=f"room_{room_id.hex}",
        room_type=request.room_type.value,
        title=request.title.strip(),
        host_id=user.id,
    )
    session.add(room)
    session.add(
        RoomParticipant(
            room_id=room.id,
            user_id=user.id,
            role=ParticipantRole.HOST.value,
        )
    )
    await session.commit()
    await session.refresh(room)
    return RoomResponse.model_validate(room)


@router.get("/active", response_model=list[RoomResponse])
async def list_active_rooms(
    session: _session_dependency,
    _: _user_dependency,
) -> list[RoomResponse]:
    rooms = await session.scalars(
        select(Room)
        .where(Room.is_active.is_(True))
        .order_by(Room.created_at.desc())
        .limit(100)
    )
    return [RoomResponse.model_validate(room) for room in rooms]


@router.post("/{room_id}/join", response_model=RoomResponse)
async def join_room(
    room_id: UUID,
    session: _session_dependency,
    user: _user_dependency,
) -> RoomResponse:
    room = await session.scalar(
        select(Room).where(Room.id == room_id).with_for_update()
    )
    if room is None or not room.is_active:
        raise HTTPException(status_code=404, detail="Room not found or has ended")

    participant = await session.scalar(
        select(RoomParticipant).where(
            RoomParticipant.room_id == room.id,
            RoomParticipant.user_id == user.id,
        )
    )
    if participant is None or participant.left_at is not None:
        participant_count = await session.scalar(
            select(func.count())
            .select_from(RoomParticipant)
            .where(
                RoomParticipant.room_id == room.id,
                RoomParticipant.left_at.is_(None),
            )
        )
        if room.room_type in (RoomType.AUDIO_CALL, RoomType.VIDEO_CALL):
            if participant_count is not None and participant_count >= 2:
                raise HTTPException(status_code=409, detail="This call is full")
        role = (
            ParticipantRole.VIEWER
            if room.room_type == RoomType.LIVE
            else ParticipantRole.SPEAKER
        )
        if participant is None:
            session.add(
                RoomParticipant(room_id=room.id, user_id=user.id, role=role.value)
            )
        else:
            participant.role = role.value
            participant.joined_at = datetime.now(UTC)
            participant.left_at = None
        await session.commit()
    return RoomResponse.model_validate(room)


@router.post("/{room_id}/leave", status_code=status.HTTP_204_NO_CONTENT)
async def leave_room(
    room_id: UUID,
    session: _session_dependency,
    user: _user_dependency,
) -> Response:
    participant = await session.scalar(
        select(RoomParticipant).where(
            RoomParticipant.room_id == room_id,
            RoomParticipant.user_id == user.id,
        )
    )
    if participant is None:
        return Response(status_code=status.HTTP_204_NO_CONTENT)
    if participant.role == ParticipantRole.HOST:
        raise HTTPException(status_code=409, detail="The host must end the room")
    if participant.left_at is None:
        participant.left_at = datetime.now(UTC)
        await session.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/{room_id}/end", response_model=RoomResponse)
async def end_room(
    room_id: UUID,
    session: _session_dependency,
    user: _user_dependency,
) -> RoomResponse:
    room = await session.get(Room, room_id)
    if room is None:
        raise HTTPException(status_code=404, detail="Room not found")
    if room.host_id != user.id:
        raise HTTPException(status_code=403, detail="Only the host can end this room")
    if not room.is_active:
        raise HTTPException(status_code=409, detail="Room has already ended")

    try:
        await LiveKitService().delete_room(room.room_name)
    except LiveKitServiceError as error:
        raise HTTPException(
            status_code=503, detail="Could not close the LiveKit room"
        ) from error

    room.is_active = False
    room.ended_at = datetime.now(UTC)
    await session.commit()
    await session.refresh(room)
    return RoomResponse.model_validate(room)
