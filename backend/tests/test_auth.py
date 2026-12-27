import pytest
from httpx import AsyncClient


@pytest.mark.asyncio
async def test_register_login_and_authenticated_me(client: AsyncClient) -> None:
    registration = await client.post(
        "/api/v1/auth/register",
        json={"email": "person@example.com", "password": "password123"},
    )
    assert registration.status_code == 201
    registration_data = registration.json()
    assert registration_data["user"]["email"] == "person@example.com"
    assert registration_data["access_token"]

    duplicate = await client.post(
        "/api/v1/auth/register",
        json={"email": "person@example.com", "password": "password123"},
    )
    assert duplicate.status_code == 409

    login = await client.post(
        "/api/v1/auth/login",
        json={"email": "person@example.com", "password": "password123"},
    )
    assert login.status_code == 200

    me = await client.get(
        "/api/v1/auth/me",
        headers={"Authorization": f"Bearer {login.json()['access_token']}"},
    )
    assert me.status_code == 200
    assert me.json()["id"] == registration_data["user"]["id"]


@pytest.mark.asyncio
async def test_login_rejects_wrong_password_and_me_requires_token(
    client: AsyncClient,
) -> None:
    await client.post(
        "/api/v1/auth/register",
        json={"email": "person@example.com", "password": "password123"},
    )
    login = await client.post(
        "/api/v1/auth/login",
        json={"email": "person@example.com", "password": "wrong-pass"},
    )
    assert login.status_code == 401

    me = await client.get("/api/v1/auth/me")
    assert me.status_code == 401
