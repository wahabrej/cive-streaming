import asyncio
from collections import defaultdict

from fastapi import WebSocket
from starlette.websockets import WebSocketDisconnect


class ConnectionManager:
    def __init__(self) -> None:
        self._rooms: dict[str, set[WebSocket]] = defaultdict(set)

    async def connect(self, room_name: str, websocket: WebSocket) -> None:
        await websocket.accept()
        self._rooms[room_name].add(websocket)

    def disconnect(self, room_name: str, websocket: WebSocket) -> None:
        connections = self._rooms.get(room_name)
        if connections is None:
            return
        connections.discard(websocket)
        if not connections:
            self._rooms.pop(room_name, None)

    async def broadcast(self, room_name: str, message: dict[str, object]) -> None:
        connections = tuple(self._rooms.get(room_name, ()))
        results = await asyncio.gather(
            *(connection.send_json(message) for connection in connections),
            return_exceptions=True,
        )
        for connection, result in zip(connections, results):
            if isinstance(result, (WebSocketDisconnect, OSError, RuntimeError)):
                self.disconnect(room_name, connection)
            elif isinstance(result, Exception):
                raise result


manager = ConnectionManager()
