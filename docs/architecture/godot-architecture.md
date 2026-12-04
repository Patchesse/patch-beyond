# Godot client architecture — Phase B

## Responsibility split

Python remains the source of truth for virtual state, time, events, signal
latency, command validation, and telemetry. Godot owns movement, station
interaction, layout, and display. `ApiClient` is the reusable HTTP adapter; it
does not calculate scientific values. The API contract is in
[`docs/api/local-api-contract.md`](../api/local-api-contract.md).

```mermaid
flowchart LR
    Player[Patchesse CharacterBody2D] --> Stations[Interactive stations]
    Stations --> Main[Mission Control UI coordinator]
    Main --> HUD[Time and mission HUD]
    Main --> Terminal[Virtual command terminal]
    Main --> Dashboard[Telemetry dashboard]
    HUD --> Client[Godot ApiClient HTTPRequest]
    Terminal --> Client
    Dashboard --> Client
    Client --> API[127.0.0.1 Python API]
    API --> Engine[Existing Phase A engine]
```

## Reusable scenes

| Path | Responsibility |
|---|---|
| `scenes/player/player.tscn` | Four-direction `CharacterBody2D`, collision shape, interaction area, camera, and placeholder drawing node. |
| `scenes/stations/mission_station.tscn` | Reusable static station with a collision body, station ID, localized label, and drawn placeholder console. |
| `scenes/world/mission_control.tscn` | Fictional top-down environment, collision walls and doorways, station instances, player spawn, and UI layers. |
| `scenes/ui/mission_hud.tscn` | Connection status, mission status, virtual time, scale, pending count, next event, and time controls. |
| `scenes/ui/command_terminal.tscn` | Allow-listed command input and command lifecycle transcript. |
| `scenes/ui/telemetry_dashboard.tscn` | Provenance-preserving display of simulated packets and measurements. |
| `scripts/input_manager.gd` | Input Map actions, text-focus guard, key reassignment, and local display/control preferences. |
| `scripts/game_menu.gd` | Resume/help/controls/settings/mission/panel navigation and confirmed reset. |

`RoomArt` draws tile-like geometry and furniture in GDScript; it is a
placeholder, not a reconstruction of a NASA or JPL facility. `Patchesse` is
also a temporary original geometric placeholder with a small glitch effect.
The final character design remains subject to approval.

## Movement and interaction

Input actions map WASD and arrow keys to four-direction movement. The player
normalizes its direction before multiplying by speed, so diagonals do not move
faster. `CharacterBody2D.move_and_slide()` provides collision response against
the room boundaries and stations. A nearby station is selected from the
player's interaction `Area2D`; pressing E emits a signal. The world coordinator
opens the terminal or telemetry panel based on the station ID.

Interaction chooses the closest overlapping target that also has an unobstructed
ray to its station-specific target point. NAV's interaction point is on the
accessible side of its console, so the existing console collision remains
solid. The exported controller speeds, visual jump behavior, collision
layers, camera bounds, and movement priorities are described in
[`docs/gameplay/player-controller.md`](../gameplay/player-controller.md).
`InputManager` blocks gameplay actions when a text field has focus and persists
rebound controls and display settings in `user://settings.cfg`. Escape is
handled in `_input` so a focused `LineEdit` cannot consume the close-panel
action. Menu navigation does not change the Python clock.

## API client and time updates

The autoloaded `ApiClient` creates an `HTTPRequest` node per request. It parses
the JSON envelope, retains the session token only in memory, uses a five
second timeout, reports transport/API errors, and retries only safe reads at
most once. It queues state-changing requests so pause, resume, time-scale,
advance, and command requests reach the service in call order. A timed-out
command or time advance is not retried because the server may already have
applied it.

The coordinator accumulates Godot's elapsed real-time deltas only while the
server-reported simulation state is running. It sends accumulated time about
every 0.1 seconds. If the UI is paused, no real-time intervals are accumulated.
This update cadence is a presentation/transport choice; the Python engine
places and processes event timestamps. The explicit Next Event button invokes
one engine event step and keeps the current pause state.

## Guided operations and tutorial

The [objective model](mission-objective-system.md) processes confirmed world
and Python API events. Mission 00 has eight stable required IDs and a separate
optional task; tutorial lessons never feed its progress counter. The
[station architecture](station-architecture.md) describes how workstation
views share that state. `TrainingDirector` presents nine replayable lessons and
records actions only from player movement, door/station operations, accepted
Python commands, confirmed clock operations, or delivered telemetry. World,
overlay, Escape handling, and menu visibility are coordinated by
`MissionControl`.

## Localization and accessibility

User-visible English labels use `tr()` keys backed by `locales/en.csv`. Future
locale columns can be added without changing the simulation protocol. Keyboard
movement, interaction, focusable buttons, text labels, and console output are
present. The engine has been run and the main layout inspected at the default
resolution. A complete keyboard-navigation, screen-reader, contrast, and
multi-resolution review remains pending; see the manual checklist.

## Rendering and version

The project selects Godot 4's Compatibility renderer and a 960×640 logical and
default window size. English UI strings are stored in `locales/en.csv` and
registered through the imported `en.en.translation` resource. Vector-drawn
placeholders use tile-sized coordinates so they remain pixel-art compatible.
Godot 4.7.2 was found at `C:\Tools\Godot\`; the project import, live-scene
movement test, live-scene UI/API test, and startup visual inspection were run.
See `docs/research/phase-b-stabilization-report.md` for commands and remaining
manual review.
