from typing import Annotated
from uuid import UUID

import jwt
from fastapi import APIRouter, Depends, HTTPException, WebSocket
from pydantic import ValidationError
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from starlette.websockets import WebSocketDisconnect

from app.api.v1.auth import get_current_user
from app.core.security import decode_access_token
from app.db.database import SessionFactory, get_session
from app.db.models import Message, Room, RoomParticipant, User
from app.schemas.message import MessageCreate, MessageResponse
from app.services.ws_manager import manager

router = APIRouter(tags=["chat"])
websocket_router = APIRouter(tags=["chat"])
_session_dependency = Annotated[AsyncSession, Depends(get_session)]
_user_dependency = Annotated[User, Depends(get_current_user)]


@router.get("/chat/messages/{room_id}", response_model=list[MessageResponse])
async def get_messages(
    room_id: UUID,
    session: _session_dependency,
    user: _user_dependency,
) -> list[MessageResponse]:
    room = await session.get(Room, room_id)
    if room is None:
        raise HTTPException(status_code=404, detail="Room not found")
    participant = await session.scalar(
        select(RoomParticipant.id).where(
            RoomParticipant.room_id == room_id,
            RoomParticipant.user_id == user.id,
            RoomParticipant.left_at.is_(None),
        )
    )
    if participant is None:
        raise HTTPException(status_code=403, detail="You are not a participant")
    rows = await session.execute(
        select(Message, User.email)
        .join(User, User.id == Message.user_id)
        .where(Message.room_id == room_id)
        .order_by(Message.created_at.desc())
        .limit(100)
    )
    messages = [
        MessageResponse(
            id=message.id,
            room_id=message.room_id,
            user_id=message.user_id,
            email=email,
            body=message.body,
            created_at=message.created_at,
        )
        for message, email in rows
    ]
    return list(reversed(messages))


async def _get_websocket_user(websocket: WebSocket) -> User | None:
    authorization = websocket.headers.get("authorization", "")
    token = (
        authorization[7:]
        if authorization.lower().startswith("bearer ")
        else websocket.query_params.get("token")
    )
    if not token:
        return None
    try:
        user_id = decode_access_token(token)
    except (jwt.PyJWTError, ValueError, KeyError):
        return None
    async with SessionFactory() as session:
        return await session.get(User, user_id)


@websocket_router.websocket("/ws/chat/{room_id}")
async def chat_socket(websocket: WebSocket, room_id: UUID) -> None:
    user = await _get_websocket_user(websocket)
    if user is None:
        await websocket.close(code=1008, reason="Authentication required")
        return

    async with SessionFactory() as session:
        room = await session.get(Room, room_id)
        participant = await session.scalar(
            select(RoomParticipant.id).where(
                RoomParticipant.room_id == room_id,
                RoomParticipant.user_id == user.id,
                RoomParticipant.left_at.is_(None),
            )
        )
    if room is None or not room.is_active:
        await websocket.close(code=1008, reason="Room not found or has ended")
        return
    if participant is None:
        await websocket.close(code=1008, reason="You are not a participant")
        return

    await manager.connect(room.room_name, websocket)
    try:
        while True:
            try:
                message_request = MessageCreate.model_validate(
                    await websocket.receive_json()
                )
            except ValidationError as error:
                await websocket.send_json(
                    {"type": "error", "detail": error.errors()[0]["msg"]}
                )
                continue

            async with SessionFactory() as session:
                current_room = await session.get(Room, room_id)
                if current_room is None or not current_room.is_active:
                    await websocket.send_json(
                        {"type": "error", "detail": "Room has ended"}
                    )
                    await websocket.close(code=1008, reason="Room has ended")
                    break
                message = Message(
                    room_id=room_id,
                    user_id=user.id,
                    body=message_request.body,
                )
                session.add(message)
                await session.commit()
                await session.refresh(message)

            payload = MessageResponse(
                id=message.id,
                room_id=message.room_id,
                user_id=message.user_id,
                email=user.email,
                body=message.body,
                created_at=message.created_at,
            )
            await manager.broadcast(
                room.room_name,
                {"type": "message", **payload.model_dump(mode="json")},
            )
    except WebSocketDisconnect:
        pass
    finally:
        manager.disconnect(room.room_name, websocket)
