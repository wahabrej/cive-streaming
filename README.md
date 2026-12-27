# Live Connect local MVP

The project keeps the backend and Flutter client side by side:

```text
live connect/
├── backend/       FastAPI, PostgreSQL, migrations, LiveKit, WebSocket chat
└── livestreaming/ Flutter mobile app
```

The MVP supports email registration/login, active room discovery, live rooms,
audio/video/group calls, JWT-gated LiveKit tokens, and persistent real-time
room chat. LiveKit development keys are for local testing only.

## Start PostgreSQL, LiveKit, and FastAPI

Prerequisites: Docker Desktop running, Python 3.12+, Flutter, and (for
two-device media tests) two Android phones on the same Wi-Fi network.

Find the Mac's Wi-Fi device and IPv4 address:

```sh
networksetup -listallhardwareports
ipconfig getifaddr en1
```

Use the device shown beneath **Hardware Port: Wi-Fi** (it is `en1` on this
Mac; it may differ on another Mac). Do not use an Ethernet or Thunderbolt
address for phones connected over Wi-Fi. Alternatively, find the address
under **System Settings → Wi-Fi → Details**.

From the project root, set up the local environment:

```sh
[ -f backend/.env ] || cp backend/.env.example backend/.env
```

The copy command creates the file only if it does not exist, so it will not
overwrite existing local credentials. If it creates the file, edit
`backend/.env` and replace `POSTGRES_PASSWORD` and `JWT_SECRET_KEY`.
Keep the password in `DATABASE_URL` in sync with `POSTGRES_PASSWORD`. Keep the
LiveKit API key/secret in `.env` in sync with `backend/livekit.yaml`. These are
development credentials; never reuse them in production.

In `backend/livekit.yaml`, set `rtc.node_ip` to the Mac's current Wi-Fi IPv4
address (uncomment the setting if needed), for example:

```yaml
  node_ip: 192.168.1.10
```

Start the stack from the project root:

```sh
cd backend && docker compose up --build
```

If the terminal is already in `backend/`, run:

```sh
docker compose up --build
```

Compose runs the Alembic migrations before starting FastAPI. Check the API with
`curl http://localhost:8001/health`; interactive docs are at
<http://localhost:8001/docs>. The host port is `8001` to avoid conflicts with
other local services; Compose forwards it to FastAPI's container port `8000`.
Use `docker compose ps` to check all three services. From another terminal in
`backend/`, run `docker compose logs -f backend livekit postgres` to follow
their logs. Keep the `up` terminal running while testing. To stop the services
without deleting PostgreSQL data, press `Ctrl+C` in the foreground terminal
or run `docker compose down` from `backend/`.

If Compose reports missing `POSTGRES_PASSWORD` or `JWT_SECRET_KEY`, make sure
`backend/.env` exists and contains both values. If it cannot connect to the
Docker daemon, start OrbStack or Docker Desktop, then rerun the `up` command.

Ports: FastAPI `8001/tcp` on the host (`8000/tcp` in the container), LiveKit
signaling `7880/tcp`, LiveKit media `7881/tcp` and `50000-50020/udp`,
PostgreSQL `5432/tcp`. The LiveKit UDP range must be allowed through the Mac
firewall. Both phones must be able to reach the Mac on the same network; this
local configuration does not include TURN for restrictive networks.

## Run the Android app

From the project root, get the client IP with the command above, then run from
`livestreaming/`. Replace `192.168.1.10` with the Mac's current Wi-Fi IP:

```sh
cd livestreaming
flutter pub get
flutter devices
flutter run \
  --dart-define=API_BASE_URL=http://192.168.1.10:8001/api/v1 \
  --dart-define=WS_BASE_URL=ws://192.168.1.10:8001 \
  --dart-define=LIVEKIT_URL=ws://192.168.1.10:7880
```

Repeat on the second phone. Android emulator defaults use `10.0.2.2`; physical
phones must use the Mac LAN IP. Android cleartext HTTP/WS is enabled for local
development. iOS simulator users can set the same three values to
`localhost`; a physical iPhone needs the Mac LAN IP.

## Two-device smoke test

1. Register a different account on each phone.
2. On phone A, create a **Live stream**. Allow camera/microphone access and
   confirm the host preview and mute/camera controls work.
3. On phone B, refresh active rooms and join the live as a viewer. Confirm
   audio/video arrives and viewer controls do not allow publishing.
4. Send chat messages from both phones. Confirm they appear on each device,
   leave/reopen chat, and confirm the messages remain in history.
5. End the live from phone A. Confirm the room disappears from the active list.
6. Create a **Group call** on A and join from B. Test both media controls,
   front/back camera, full chat, and leave/rejoin.
7. Optionally exercise **Audio call** and **Video call**; these are limited to
   two active participants.

If signaling works but media does not, re-check `rtc.node_ip`, the LiveKit UDP
port range, Mac firewall, and that both phones are on the same LAN.

## Tests and build checks

Backend tests use SQLite for isolation (no running PostgreSQL/LiveKit needed):

```sh
cd backend
python3.12 -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt
JWT_SECRET_KEY=local-test-secret-key-with-at-least-32-characters python -m pytest -q
```

Flutter checks:

```sh
cd livestreaming
flutter analyze
flutter test
flutter build apk --debug
```
# cive-streaming
