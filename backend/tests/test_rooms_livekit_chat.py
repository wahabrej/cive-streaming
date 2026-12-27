import jwt
import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient
from httpx import AsyncClient

from app.services.livekit_service import LiveKitService


async def _register(client: AsyncClient, email: str) -> str:
    response = await client.post(
        "/api/v1/auth/register",
        json={"email": email, "password": "password123"},
    )
    assert response.status_code == 201, response.text
    return response.json()["access_token"]


@pytest.mark.asyncio
async def test_room_join_capacity_and_host_only_end(
    client: AsyncClient,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    async def close_livekit_room(self: LiveKitService, room_name: str) -> None:
        return None

    monkeypatch.setattr(LiveKitService, "delete_room", close_livekit_room)
    host_token = await _register(client, "host@example.com")
    guest_token = await _register(client, "guest@example.com")
    full_token = await _register(client, "full@example.com")
    host_headers = {"Authorization": f"Bearer {host_token}"}
    guest_headers = {"Authorization": f"Bearer {guest_token}"}
    full_headers = {"Authorization": f"Bearer {full_token}"}

    response = await client.post(
        "/api/v1/rooms",
        json={"room_type": "video_call", "title": "Quick call"},
        headers=host_headers,
    )
    assert response.status_code == 201
    room_id = response.json()["id"]

    assert (
        await client.post(f"/api/v1/rooms/{room_id}/join", headers=guest_headers)
    ).status_code == 200
    full_join = await client.post(
        f"/api/v1/rooms/{room_id}/join", headers=full_headers
    )
    assert full_join.status_code == 409
    assert (
        await client.post(f"/api/v1/rooms/{room_id}/leave", headers=guest_headers)
    ).status_code == 204
    assert (
        await client.post(f"/api/v1/rooms/{room_id}/join", headers=full_headers)
    ).status_code == 200
    assert (
        await client.post(f"/api/v1/rooms/{room_id}/join", headers=guest_headers)
    ).status_code == 409

    forbidden_end = await client.post(
        f"/api/v1/rooms/{room_id}/end", headers=guest_headers
    )
    assert forbidden_end.status_code == 403
    ended = await client.post(
        f"/api/v1/rooms/{room_id}/end", headers=host_headers
    )
    assert ended.status_code == 200
    assert ended.json()["is_active"] is False


@pytest.mark.asyncio
async def test_livekit_grants_enforce_publish_and_subscribe_roles(
    client: AsyncClient,
) -> None:
    host_token = await _register(client, "host@example.com")
    viewer_token = await _register(client, "viewer@example.com")
    host_headers = {"Authorization": f"Bearer {host_token}"}
    viewer_headers = {"Authorization": f"Bearer {viewer_token}"}

    room = await client.post(
        "/api/v1/rooms",
        json={"room_type": "live", "title": "My live"},
        headers=host_headers,
    )
    assert room.status_code == 201
    room_id = room.json()["id"]
    assert (
        await client.post(
            f"/api/v1/rooms/{room_id}/join", headers=viewer_headers
        )
    ).status_code == 200

    host_response = await client.post(
        "/api/v1/livekit/token",
        json={"room_id": room_id, "role": "host"},
        headers=host_headers,
    )
    viewer_response = await client.post(
        "/api/v1/livekit/token",
        json={"room_id": room_id, "role": "viewer"},
        headers=viewer_headers,
    )
    assert host_response.status_code == 200
    assert viewer_response.status_code == 200

    host_grants = jwt.decode(
        host_response.json()["token"],
        "live-connect-local-dev-secret-change-before-deploy",
        algorithms=["HS256"],
    )["video"]
    viewer_grants = jwt.decode(
        viewer_response.json()["token"],
        "live-connect-local-dev-secret-change-before-deploy",
        algorithms=["HS256"],
    )["video"]
    assert host_grants["canPublish"] is True
    assert host_grants["canSubscribe"] is True
    assert host_grants["canPublishData"] is True
    assert viewer_grants["canPublish"] is False
    assert viewer_grants["canSubscribe"] is True
    assert viewer_grants["canPublishData"] is False

    escalation = await client.post(
        "/api/v1/livekit/token",
        json={"room_id": room_id, "role": "speaker"},
        headers=viewer_headers,
    )
    assert escalation.status_code == 403


def test_websocket_chat_is_saved_and_returned_in_history(
    app: FastAPI,
) -> None:
    with TestClient(app) as client:
        registration = client.post(
            "/api/v1/auth/register",
            json={"email": "chatter@example.com", "password": "password123"},
        )
        assert registration.status_code == 201
        token = registration.json()["access_token"]
        headers = {"Authorization": f"Bearer {token}"}
        room = client.post(
            "/api/v1/rooms",
            json={"room_type": "group_call", "title": "Team room"},
            headers=headers,
        )
        assert room.status_code == 201
        room_id = room.json()["id"]
        guest_registration = client.post(
            "/api/v1/auth/register",
            json={"email": "guest@example.com", "password": "password123"},
        )
        guest_headers = {
            "Authorization": f"Bearer {guest_registration.json()['access_token']}"
        }
        assert (
            client.post(
                f"/api/v1/rooms/{room_id}/join",
                headers=guest_headers,
            ).status_code
            == 200
        )

        with client.websocket_connect(
            f"/ws/chat/{room_id}?token={token}",
            headers=headers,
        ) as host_socket:
            with client.websocket_connect(
                f"/ws/chat/{room_id}",
                headers=guest_headers,
            ) as guest_socket:
                host_socket.send_json({"body": "  Hello everyone  "})
                host_event = host_socket.receive_json()
                guest_event = guest_socket.receive_json()
                assert host_event["type"] == guest_event["type"] == "message"
                assert host_event["body"] == guest_event["body"] == "Hello everyone"

        history = client.get(f"/api/v1/chat/messages/{room_id}", headers=headers)
        assert history.status_code == 200
        assert len(history.json()) == 1
        assert history.json()[0]["body"] == "Hello everyone"
        assert history.json()[0]["email"] == "chatter@example.com"
        guest_history = client.get(
            f"/api/v1/chat/messages/{room_id}",
            headers=guest_headers,
        )
        assert guest_history.status_code == 200
        assert guest_history.json()[0]["id"] == history.json()[0]["id"]
