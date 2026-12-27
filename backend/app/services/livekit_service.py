from datetime import timedelta
from uuid import UUID

import aiohttp
from livekit import api

from app.core.config import get_settings


class LiveKitServiceError(Exception):
    pass


class LiveKitService:
    def __init__(self) -> None:
        settings = get_settings()
        self._api_key = settings.livekit_api_key
        self._api_secret = settings.livekit_api_secret.get_secret_value()
        self._url = settings.livekit_url
        self._token_expiration = timedelta(
            minutes=settings.livekit_token_expire_minutes
        )

    def create_token(
        self,
        *,
        room_name: str,
        user_id: UUID,
        can_publish: bool,
    ) -> str:
        grants = api.VideoGrants(
            room_join=True,
            room=room_name,
            can_publish=can_publish,
            can_subscribe=True,
            can_publish_data=can_publish,
        )
        return (
            api.AccessToken(self._api_key, self._api_secret)
            .with_identity(str(user_id))
            .with_grants(grants)
            .with_ttl(self._token_expiration)
            .to_jwt()
        )

    async def delete_room(self, room_name: str) -> None:
        client = api.LiveKitAPI(
            self._url,
            self._api_key,
            self._api_secret,
        )
        try:
            await client.room.delete_room(api.DeleteRoomRequest(room=room_name))
        except api.TwirpError as error:
            if error.status == 404:
                return
            raise LiveKitServiceError("LiveKit room deletion failed") from error
        except (aiohttp.ClientError, TimeoutError) as error:
            raise LiveKitServiceError("LiveKit room deletion failed") from error
        finally:
            await client.aclose()
