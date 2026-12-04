# Local API contract — Phase B

## Purpose and limits

The API is a local adapter between Godot and the existing Python simulation
engine. It does not implement physics, command behavior, or telemetry rules of
its own. It does not connect to NASA, JPL, Voyager 1, or any operational
spacecraft system. It uses only Python's standard library at runtime.

The server binds only to `127.0.0.1`. The port defaults to `8765`; configure it
with `--port` or `PATCH_BEYOND_API_PORT`. Godot always uses the IPv4 loopback
address and reads the same optional environment variable.

## JSON envelopes and authentication

Successful responses have this shape:

```json
{"data": {"status": "ok"}}
```

Errors have this shape:

```json
{"error": {"code": "invalid_request", "message": "..."}}
```

`GET /health` is unauthenticated. Before a session exists, the first
`POST /api/v1/simulation/reset` creates one and returns a fresh, random
`session_token`. Godot holds that token in memory and sends it as
`Authorization: Bearer <token>` on protected routes. Once a session exists,
reset also requires its current token. Reset revokes the old token and clears
the in-memory command and event history. Tokens are not stored in the
repository or written to disk.

All non-health routes require a session. Expected status codes are `400` for
invalid JSON or framing, `401` for a missing or invalid token, `404` for an
unknown route, `405` for a method that is not supported, `409` for a missing
session or simulation conflict, `413` for a body larger than 64 KiB, `415` for
a non-JSON body, and `422` for invalid request fields. Server failures return
`500` with a generic message.

## Routes

| Method | Route | Authentication | Request / result |
|---|---|---|---|
| `GET` | `/health` | None | Service status and whether a session exists. |
| `GET` | `/api/v1/simulation/state` | Bearer token | Session ID, current time, pause state, time scale, pending count and next event, virtual spacecraft state, and command records. |
| `POST` | `/api/v1/simulation/reset` | First reset may bootstrap; later resets require the current token | Optional `distance_km` and `processing_seconds`; returns state and the new session token. Defaults are `299792.458` km and `0.25` s. The new session starts paused at time zero. |
| `POST` | `/api/v1/simulation/pause` | Bearer token | Empty JSON object; pause virtual time. |
| `POST` | `/api/v1/simulation/resume` | Bearer token | Empty JSON object; resume virtual time. |
| `POST` | `/api/v1/simulation/advance` | Bearer token | `{"real_seconds": 0.1}`; apply the current time scale and process events through the resulting target time. Maximum request interval is 86400 s. |
| `POST` | `/api/v1/simulation/next-event` | Bearer token | Empty JSON object; process one next event, including while paused. |
| `POST` | `/api/v1/simulation/time-scale` | Bearer token | `{"factor": 10}`; accepted range is 0.01 through 10000. |
| `POST` | `/api/v1/commands` | Bearer token | A required request ID, command type, and parameter object; returns a command record. |
| `GET` | `/api/v1/telemetry` | Bearer token | Simulated telemetry packets and their measurements. |
| `GET` | `/api/v1/events` | Bearer token | Processed event history. |
| `GET` | `/api/v1/commands/catalog` | Bearer token | Command allow-list with registered syntax, required/optional parameters, examples, and expected responses. |

Command request example:

```json
{
  "request_id": "godot-command-000001",
  "command_type": "request_telemetry",
  "parameters": {}
}
```

The engine's current allow-list is `get_state`, `request_telemetry`, and
`transition_state` with one `target_state` value. The terminal accepts only
these command forms. A syntactically valid but unsupported API command is
rejected by the existing engine after its modeled arrival and processing
events.

The authenticated command catalog is generated from the same registry entries
that the processor executes. Godot uses it for terminal help and validation
hints; it does not create additional executable commands.

`request_id` is an idempotency key scoped to one session. Repeating the same
ID and same command returns the original command record and does not enqueue a
second command. Reusing that ID with a different command returns `409`.
Godot does not automatically retry state-changing requests. Its HTTP client
uses a five-second timeout and retries a failed safe `GET` at most once.

## Link and delivery data

Authenticated simulation state includes `link` with ground station, target, distance in km, one-way latency, processing and nominal round-trip duration in seconds. The values come from the active Python link. The telemetry response includes `session_id` so Godot can reject stale packets after reset. During `response_in_transit` the command record reports processing progress. The response, result and telemetry packet become visible after the model records return arrival.

## Time behavior

The Python clock is authoritative. The Godot client aggregates elapsed
real-time updates and sends `real_seconds`; the API multiplies this interval
by the current acceleration factor and converts it to integer nanoseconds.
The engine then processes due events in `(scheduled time, priority, insertion
sequence)` order. Each signal event retains the physical latency assigned by
the Phase A model; frame rate changes when a due event is noticed, not its
scheduled or recorded event time.

Pause prevents `/advance` from changing virtual time or processing events. It
still records the supplied real interval. `/next-event` explicitly processes
exactly one event while paused and leaves the clock paused. Resume returns to
real-time updates. A time-scale change affects only future real-time updates;
it never alters a scheduled signal latency. State-changing requests are
serialized in Godot and all service access is protected by a Python `RLock`.

## Data provenance

Telemetry response packets are serialized from `TelemetryPacket` and
`TelemetryMeasurement`. They preserve name, scalar value, unit, virtual
timestamp, source, origin, provenance, and model version. Phase B currently
shows only the existing generated `Simulated` status value; it does not claim
to include documented Voyager measurements or reconstructed mission data.

## Local launch

From Git Bash, with the project's `.venv` installed and Godot available on
`PATH`:

```bash
bash scripts/launch-phase-b.sh
```

To select an executable or port explicitly:

```bash
GODOT_BIN="/c/Tools/Godot/Godot_v4.exe" PATCH_BEYOND_API_PORT=8766 bash scripts/launch-phase-b.sh
```
