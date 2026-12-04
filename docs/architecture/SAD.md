# Software Architecture Description — Phase A and Phase B

**Project:** PATCH Beyond — **Status:** Phase A implementation description;
not an approval of ERS-001.

## Authority and scope

The project brief identifies ERS-001 v0.6 as the governing draft, but the
document was not present in the local checkout. The architecture below is
based on the explicit Phase A requirements supplied with the brief. The
separate proposed `docs/requirements/SRS.md` was inspected but was not treated
as a substitute for ERS-001. No Voyager 1 hardware behavior is inferred.

Phase A is a local Python 3.13 engine. It models fixed-distance ideal signal
propagation, virtual time, discrete events, a generic spacecraft status,
structured virtual commands, and simulated telemetry. There is no GUI, socket,
external service, operational command interface, database, or session restore.

## Runtime structure

```mermaid
flowchart LR
    CLI[CLI / future interface] --> CMD[Command]
    CMD --> LINK[CommunicationLink]
    LINK --> Q[EventQueue]
    Q --> ENG[SimulationEngine]
    ENG --> CLK[VirtualClock]
    ENG --> LINK
    LINK --> PROC[CommandProcessor]
    PROC --> REG[CommandRegistry]
    PROC --> SC[SpacecraftState]
    PROC --> TG[TelemetryGenerator]
    TG --> PKT[TelemetryPacket]
    LINK --> OUT[Virtual ground response]
```

The command processor is the application service for state queries, telemetry
requests, and allowed state transitions. A future terminal or GUI should call
this same service rather than implement its own command behavior.

## Module responsibilities

| Package | Responsibility |
|---|---|
| `physics` | Exact project constants and finite, non-negative SI distance conversions. |
| `communications.latency` | Pure fixed-distance vacuum light-time equations. |
| `simulation.clock` | Integer-nanosecond simulated time, pause state, and explicit real-time scaling input. |
| `simulation.event_queue` | Heap ordered by virtual time, integer priority, and insertion sequence. |
| `simulation.engine` | Handler dispatch, event advancement, error records, and same-time loop limit. |
| `spacecraft.state` | Generic status values and allowed transitions. |
| `commands` | Command value object, explicit registry, validation, and application processing. |
| `communications` | In-process messages and event-scheduled outbound/return propagation. |
| `telemetry` | Versioned telemetry values with provenance and JSON-compatible serialization. |
| `cli` | Reproducible offline scenario and text/JSON output. |
| `api` | Standard-library loopback HTTP adapter, request validation, session token, and API server. |

Only Python's standard library is used at runtime. No randomness or system
timestamps are used in the demonstration output.

## Event and command flow

The ground station creates a command at the current virtual instant. The link
schedules a command-arrival event one one-way light time later. That event
schedules processing completion after the configured processing duration. The
command processor validates and executes the command only at processing
completion. A return-response event is then scheduled one more light time
later. Thus, a state transition cannot occur before command arrival and
processing; the ground response cannot arrive before both propagation legs and
processing have elapsed.

The command registry contains `get_state`, `request_telemetry`, and
`transition_state`. Parameters are validated before an action runs. Unknown
command types and invalid transitions produce rejected command results; they
do not partially update the spacecraft state. Commands do not invoke operating
system facilities.

## Determinism and failure behavior

Events are ordered by `(scheduled_time_ns, priority, sequence)`. Lower integer
priority is processed first; equal keys retain insertion order. A handler
exception consumes that event, creates a failed event record, and allows later
events to continue. This policy is visible in the result log.

At most 10,000 events may be processed at one nanosecond timestamp by default.
Attempting one more raises `EventLoopLimitError` before the next event is
removed. Events at the current instant are allowed, so this limit bounds
zero-time event chains.

`run()` and `run_until()` stop while paused. `process_next_event()` is an
explicit single-step operation and may process one event while paused; the
clock remains paused. No method sleeps or reads a wall clock. The clock's
real-time scaling method only uses a duration explicitly supplied by a caller.

## Data and scientific limits

Distances are meters internally; durations are seconds at APIs and integer
nanoseconds in the event timeline. Signal time uses `distance_m / c` and
`2 * distance_m / c + processing_s`, with the exact project value
`c = 299792458 m/s`. The link distance is fixed for a run, and propagation is
ideal in vacuum.

Telemetry currently describes only the model's categorical operational
status. It is labelled `Simulated`, carries a model version, and does not
claim to be measured Voyager data. A generic `SpacecraftState` is not a
Voyager 1 emulation. The detailed FDS reconstruction remains outside Phase A.

## Verification and future extension

The module boundaries are exercised by unit, integration, timing, and
reproducibility tests. `docs/verification/RTM.md` maps the Phase A requirement
IDs provided in the brief; `docs/verification/VVP.md` records verification
status and limits. Persistence, complete pause/resume restoration, and
mission adapters remain future work in the Phase A baseline.

## Phase B interactive architecture

Phase B adds a small HTTP boundary without changing the scientific modules.
The server in `patch_beyond.api.server` binds only to IPv4 loopback. Its
`SimulationApi` service serializes each request under one `RLock` and calls
the existing clock, engine, communication link, command processor, and
telemetry generator. It contains no second latency equation or duplicate
command implementation. A new engine operation, `advance_real_time`, applies
the virtual clock's selected acceleration factor and processes events at
their original scheduled nanosecond times.

Godot is a presentation client. `ApiClient` uses `HTTPRequest`, holds the
session token in memory, applies a timeout, queues state-changing requests,
and retries safe reads only. Player movement and station detection do not
call Python directly; the mission coordinator opens the terminal or telemetry
panel, and each panel uses the same client/API route as every other control.
`InputManager` owns key mappings, focus rules, rebinding, and local settings;
`GameMenu` owns navigation and confirmed reset. The exact wire schema is
documented in `docs/api/local-api-contract.md`.

```mermaid
flowchart LR
    Player[CharacterBody2D] --> Station[Interactive stations]
    Station --> UI[Mission UI coordinator]
    UI --> HUD[HUD and time controls]
    UI --> Terminal[Allow-listed terminal]
    UI --> Telemetry[Provenance dashboard]
    HUD --> Client[Godot HTTPRequest client]
    Terminal --> Client
    Telemetry --> Client
    Client --> API[127.0.0.1 JSON API]
    API --> Core[Existing Python simulation core]
```

Time semantics are explicit: Godot sends an accumulated real-time duration
only while the last reported state is running. The Python engine multiplies
that duration by the time-scale value. Pause ignores virtual advancement;
event stepping explicitly processes one event and leaves the clock paused.
Frame timing controls update cadence only; event timestamps and physical
signal delays stay in the Python engine. This does not make total simulation
time independent of elapsed user real time.

The project uses GDScript, a 960×640 logical/default viewport, and Godot's
Compatibility renderer. Temporary vector-drawn art is used for Patchesse,
stations, and room decoration. The initial room is fictional, and the
Patchesse design remains provisional. Godot 4.7.2 was found under
`C:\Tools\Godot\`; project import, movement, UI/API tests, and startup visual
inspection were run. Multi-resolution and accessibility review remains
manual; see `docs/research/phase-b-stabilization-report.md`.

FastAPI was evaluated and not selected for this small offline tool. The ADR
records its MIT license, framework dependencies, ASGI server requirement,
advantages, and trade-offs. No Python runtime package was added.
