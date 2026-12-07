# Verification and Validation Plan — Phase A and Phase B

This document records Phase A regressions and the current Phase B verification.
The ERS-001 v0.6 source document was unavailable locally; requirement names and
IDs below come from the supplied project brief, not an independent review of
the full ERS. No external scientific references were accessed during this work.

## Verification methods

| Method | Evidence |
|---|---|
| Unit test | Pure calculations, validation boundaries, state transitions, queue ordering, command validation, and telemetry encoding. |
| Integration test | Outbound event, command-processing completion, state change timing, return event, and telemetry response. |
| Reproducibility test | Two identical `run_demo` calls produce equal Python structures and JSON text. |
| Static analysis | Ruff format/lint and strict mypy on the `src` package. |
| Dependency check | `pip check`; runtime dependency list remains empty. |
| CLI demonstration | `python -m patch_beyond`, `--json`, and JSON file export. |
| Isolation guard | AST-based test rejects direct imports of common network/process modules and calls to `eval`, `exec`, `system`, or `popen` in runtime source. This is a scoped static guard, not a security certification or OS-level network monitor. |

## Acceptance cases from the brief

| ID | Acceptance intent | Status | Evidence and limitation |
|---|---|---|---|
| V-01 | At 299792.458 km, one-way light time is 1 s within 0.001 s. | Verified | `tests/unit/communications/test_latency.py`; result is 1.0 s. |
| V-02 | Response arrives after outbound propagation, processing, and inbound propagation. | Verified | `tests/integration/test_communication_round_trip.py`; 1 s + 0.25 s + 1 s = 2.25 s. |
| V-03 | Pause prevents ordinary clock advancement. | Partial | Unit tests verify ordinary advances stop and queued events remain; explicit `process_next_event()` is documented as a permitted one-event step while paused. Full saved-session restoration is not implemented. |
| V-05 | Core scenario runs offline; full session saving remains pending. | Partial | CLI runs locally with no runtime network dependency; complete session persistence is absent. No OS-level network capture was performed. |
| V-07 | Equal configuration and inputs produce equal results. | Verified | `tests/integration/test_reproducibility.py`; no random seeds or real timestamps enter the result. |
| V-08 | Audit sources, units, assumptions, and model limits. | Partial | Units and assumptions are documented. ERS-001 and the listed external source content were not available or consulted, so source audit is incomplete. |
| V-09 | Verify no operational-spacecraft communication route exists. | Partial | Runtime source has no socket/network client and has an AST import/call guard. This does not prove absence of every indirect or future route and is not a formal security assessment. |

## Required local quality gates

Run from the repository root with the project virtual environment active:

```bash
python -m pip check
python -m ruff format --check src tests
python -m ruff check src tests
python -m mypy src
python -m pytest -v
python -m patch_beyond
```

The final run results are recorded in `docs/research/phase-a-report.md` after
all documentation changes. Tests do not establish scientific validation of a
Voyager replica; they verify the small models and software behavior stated
here.

## Mission 00 verification

Use the [gameplay matrix](gameplay-test-matrix.md), [workstation matrix](workstation-test-matrix.md) and [mission acceptance](mission-acceptance-tests.md) for the guided iteration. Headless evidence covers input, callbacks and state. Rendered captures provide layout evidence.

## Phase B checks and evidence

### Executed Python checks

The Phase B suite adds engine and black-box loopback API coverage. The
engineering report records the exact final counts and command outputs. These
checks validate only the documented generic simulation and adapter contract.

| Check | Expected evidence | Result |
|---|---|---|
| Phase A regression | Existing latency, event ordering, commands, state, telemetry, isolation, and reproducibility tests remain green. | `docs/research/phase-b-report.md`. |
| Engine real-time update | Acceleration maps explicit real seconds to a virtual target; due events execute at their scheduled times; pause blocks regular advancement. | `tests/unit/simulation/test_engine.py`. |
| API health, session, and authorization | Health works without a token; first reset returns a token; protected routes reject missing or invalid tokens. | `tests/integration/test_local_api.py`. |
| API validation and error envelope | Invalid JSON and invalid fields return structured errors. | `tests/integration/test_local_api.py`. |
| Command idempotency and ordering | Same request ID does not enqueue twice; changed payload conflicts; concurrent retries share one command; simultaneous commands retain submission order. | `tests/integration/test_local_api.py`. |
| Pause, resume, scale, event step | Paused time remains fixed; resume applies the selected scale; explicit step processes one event. | `tests/integration/test_local_api.py`. |
| API round trip and telemetry | Response time is 2.25 s at the demonstration configuration; telemetry preserves source, unit, value, timestamp, origin, and `Simulated` provenance. | `tests/integration/test_local_api.py`. |
| Loopback boundary | Server construction rejects a non-loopback bind; tests talk only to `127.0.0.1`. | `tests/integration/test_local_api.py`; no OS-level packet capture was run. |
| Ruff, mypy, dependency check, CLI | Format/lint/type checks, `pip check`, and CLI demonstration. | Exact final executions in `docs/research/phase-b-report.md`. |

### Executed Godot checks

Godot 4.7.2 was found at `C:\Tools\Godot\`. The project import, startup,
live-scene tests, and rendered captures were run. Each API integration test
used a fresh local Python process/session on `127.0.0.1` (port 18789 for the
final verification pass).

| Check | Command / evidence | Result and scope |
|---|---|---|
| Project import and translation import | `Godot_v4.7.2-stable_win64_console.exe --headless --editor --path client/godot --quit --import` | PASS: exit 0; Godot scanned project classes, imported translations, and generated caches with the approved local profile. |
| Main scene startup | `Godot_v4.7.2-stable_win64_console.exe --headless --path client/godot --quit-after 120` with the local API | PASS: exit 0; main scene ran for 120 frames against Python with no runtime errors. Physical rendering is not covered by this check. |
| Movement smoke | `--script res://tests/movement_smoke_test.gd` with a new API process | PASS: WASD/arrows, actual position deltas, diagonal normalization, speed modes, visual jump return, walls, station interaction, UI recovery, and movement while Python is paused. |
| Mission progress | `--script res://tests/mission_progress_test.gd` | PASS: fixed 8/8 total, unique evidence, ordering, rejected commands, stale sessions, optional objective, reset, mission change, and tutorial separation. |
| Mission definition validation | `--script res://tests/mission_definition_validation_test.gd` | PASS: rejects missing actions, incorrect destinations, unsupported operation IDs, and commands absent from Python's registry; validates live station controls and walkable routes. |
| Facility navigation | `--script res://tests/navigation_guidance_test.gd` | PASS: AStar follows walkable geometry, stops at a closed door, updates after opening, and hides while a workstation is open. |
| Operations Notebook | `--script res://tests/operations_notebook_test.gd` | PASS: categories, search, duplicate suppression, opening/removal, save confirmation, and ConfigFile persistence. |
| Notebook process restart | `--script res://tests/notebook_process_persistence_test.gd` | PASS: one Godot process writes an entry and a second process reloads it from the isolated ConfigFile. |
| Functional UI/API | `--script res://tests/phase_b_functional_test.gd` with a fresh API process | PASS: tutorial actions, menu/settings/rebinding, focus/Escape, F1–F4, station prompts, pause/time scales, command search/manual typing, 2.25 s telemetry and reset; tutorial review preserves an active 1/8 mission session and time. |
| Guided Mission 00 | `--script res://tests/guided_mission_test.gd -- --capture-training` in Godot GUI with a fresh API process | PASS: MCC Start/Resume, Python-confirmed telemetry and 2.25 s round trip, 8/8 objectives, door traversal/collisions, optional NAV, results/review/reset; generated the training captures. |
| Rendered visual capture | `--script res://tests/visual_capture_test.gd` in Godot GUI | PASS on 6 Dec 2026: launch menu, tutorial, main and notebook at five window sizes; fullscreen; sidebar and controls bar do not overlap; station labels, square keycap, spacecraft text separation, alternate timing/distance, menus and reset. Updated screenshots are in `docs/verification/screenshots/`. |
| Python Phase A/B regression | `.\.venv\Scripts\python.exe -m pytest -q` with permission for loopback | PASS: 90 tests in 7.43 s. |
| Python quality gates | `pip check`; Ruff format/check; `mypy src`; `python -m patch_beyond` | PASS: dependencies clean, 44 files formatted, lint clean, 31 source files typed, CLI response at 2.25 s. |
| Graphical startup observation | Godot GUI at default resolution with a fresh API service | Observed room, player, stations, HUD, and compact controls guide. Connect displayed live paused time, scale, pending count, and mission status; menu and mission view displayed the same backend state. Continuous physical input, alternative displays, and accessibility remain pending. |

The first run without local socket/file permissions reported environment
restrictions. Repeating pytest with loopback access and Godot import with
local write permission completed all checks successfully. These runs do not
replace the physical keyboard, mouse, localization, color-contrast and
accessibility checks in `docs/verification/manual-gameplay-checklist.md`.

### Additional launch and tutorial verification — 6 December 2026

The audit found that the scene did not open the main menu at startup. The
existing menu already contained the requested choices, but the player first
saw the gameplay HUD and a tutorial welcome panel could block movement behind
the menu. The tutorial had nine lessons and omitted explicit mission start,
Operations Notebook use, and safe restart. Those are integration gaps rather
than defects in the Python simulation.

The scene now opens the existing main menu on launch. **Start Tutorial** begins
the first action lesson, while **Start Training Mission** takes the player to
MCC-01 without starting the mission until the player selects **Start Mission**.
Tutorial progression now has twelve lessons. Mission initiation only completes
after MCC reports a real start/resume; Notebook requires actually opening and
closing it; Restart requires opening the mission confirmation and cancelling
it. The confirmation now emits an explicit cancellation signal. Review checks
cover mission/session preservation for Notebook, Restart Training, and help.

Latest checks after these changes:

- `guided_mission_test.gd`: PASS with fresh local Python; Start Training menu
  action opens MCC without starting the mission, then explicit MCC initiation
  starts it once. Eight mandatory objectives, real telemetry response, door
  passage, navigation and reset remained passing.
- `phase_b_functional_test.gd`: PASS with a fresh Python process; Start Tutorial
  begins the action-based sequence, the mission-start lesson begins through MCC,
  the AStar route leads to MCC-01, Notebook opens and closes through F5, restart
  lesson confirms and cancels, and Restart Training preserves the active mission
  and Python session.
- `movement_smoke_test.gd`: PASS with fresh Python; actual player movement,
  cardinal/diagonal controls, walls, interaction, interface recovery and
  movement with the scientific clock paused.
- `visual_capture_test.gd`: PASS in Godot’s rendered window, including the new
  [launch menu](screenshots/launch-menu.png), five window sizes, Notebook,
  fullscreen and existing workstation captures.
- `mission_progress_test.gd` and `navigation_guidance_test.gd`: PASS; the
  tutorial denominator is now 12, still separate from the mission’s 8 required
  objectives.

The initial menu and responsive layout were visually captured. Physical
keyboard-only use, localization, color contrast and assistive-technology checks
remain manual; see `manual-gameplay-checklist.md`.

The latest guided-mission rerun passed without screenshot capture. A rerun with
`--capture-training` stopped when Godot could not overwrite the existing
`training-door-closed.png`; the earlier training captures remain in place, and
the separate rendered visual-capture test passed and refreshed the launch/menu
screenshots. No gameplay assertion failed in the no-capture guided run.

### Interactive tutorial synchronization and simulation panel — 7 December 2026

The added diagnosis, per-acceptance status, mission step 6 walkthrough, changed
files and remaining manual checks are recorded in
[`phase-b-tutorial-synchronization-report.md`](../research/phase-b-tutorial-synchronization-report.md).
The original 18/31 manual acceptance result and its thirteen unresolved IDs
remain visible there; automated evidence does not convert developer acceptance
to a pass.

| Check | Result and scope |
|---|---|
| Godot headless import and GDScript parse | PASS after the GuidedAction pointer and simulation dialog changes. Godot printed an intermittent Windows safe-save warning for its profile/cache, but finished the import successfully. |
| `mission_location_authorization_test.gd` | PASS: station-specific access, current-action strip, stable MCC button target, click-through protection, reduced-motion mode, COM/TLM checks. |
| `mission_progress_test.gd` | PASS: fixed 8/8 denominator, unique evidence, sequence, rejected/stale events, optional tasks, reset and tutorial separation. |
| `navigation_guidance_test.gd` | PASS: walkable AStar routes, closed-door stop, route update and route hiding while UI is open. |
| `movement_smoke_test.gd` with fresh Python API | PASS: actual movement, collisions, interaction, UI recovery, 10-second crouch hold, clock-pause independence and API. |
| `phase_b_functional_test.gd` with fresh Python API | PASS: tutorial actions, settings including reduce-motion, rebinding, focus/Escape, clock actions, commands, telemetry and reset. |
| `guided_mission_test.gd` with fresh Python API | PASS: all eight mandatory objectives, Python response, station traversal/collisions, optional NAV, review/completion and reset. |
| `visual_capture_test.gd` with fresh Python API | PASS: five window sizes, fullscreen, 1280×720 simulation panel values and controls, scroll-to-navigation and close. The capture is [`simulation-data-and-controls.png`](screenshots/simulation-data-and-controls.png); the MCC pointer is visible in [`workstation-control.png`](screenshots/workstation-control.png). |
| Python Phase A/B checks | PASS from the preceding run: `pytest` 90/90, Ruff format/lint, strict mypy, `pip check` and CLI. This iteration changed Godot only; no Python scientific source was modified. |

The simulation dialog reads authoritative values from the existing Python API;
an empty event queue is shown as “Next event: —”. The visual run used OpenGL 3.3
on an NVIDIA RTX 2050. Physical keyboard/mouse acceptance, screen-reader use,
full contrast review, localization and art approval remain manual. A transient
PNG save warning occurred on one earlier capture attempt; retry succeeded, and
the latest full visual run exited 0.

## Phase B guidance and operations repair — 6 December 2026

### Root cause

The movement controller and physical collision shapes were functioning. The
mission became unclear at its response objective: the Python clock starts
paused, the objective text said to wait, and the required **Next Event** action
was inside collapsed simulation controls. The destination switches from COM-01
to TLM-01 only after Python reports the return response. This made a working
mission appear stalled and obscured the next required action.

The Operations Notebook was reachable mainly through a keyboard shortcut and
had no persistent clickable access. Its save feedback also needed to reflect
the result of the ConfigFile write. Facility colliders were present, but the
AStar walkability map was debug-only, so normal play had no route guidance.

### Corrective changes

| Area | Files | Change |
|---|---|---|
| Mission instructions | `client/godot/missions/deep_space_001.json`, `scripts/guided_mission.gd`, `scripts/training_director.gd` | Instructions and Need Help now use the current Python event, destination, interaction binding and expected outcome. Response guidance stays at COM-01 and directs the player to select Next Event; TLM-01 is shown after the response arrives. |
| Wayfinding | `scripts/facility_layout.gd`, `scripts/training_director.gd` | AStar walkability initializes in normal builds, routes follow traversable geometry and stop at closed doors, and route markers hide while a workstation is open. Physical colliders remain intact. |
| Controls and recovery | `scripts/mission_hud.gd`, `scripts/mission_control.gd`, `scripts/game_menu.gd`, `scripts/input_manager.gd` | Added persistent clickable access to Help, Mission, Telemetry, Terminal, Notebook, clock and Next Event. F5 opens the Notebook while preserving/restoring the prior panel and focus. Reset actions require confirmation. Sidebar fits above the controls bar at 720p. |
| Notebook persistence | `scripts/operations_notebook.gd` | Stable note IDs, explicit persisted-save confirmation, rollback after write errors and a visible Save note button. |
| Mission contract | `scripts/mission_definition_validator.gd`, `tests/mission_definition_validation_test.gd` | Validates instructions, outcomes, destination identities and routes, matching controls, and Python's supported command registry. Mission start is blocked when validation fails. |
| Regression coverage | `tests/movement_smoke_test.gd`, `tests/navigation_guidance_test.gd`, `tests/notebook_process_persistence_test.gd`, `tests/phase_b_functional_test.gd`, `tests/guided_mission_test.gd`, `tests/visual_capture_test.gd` | Verifies real position changes, wall/door collisions, route behavior, persistence across processes, reset confirmation, live command catalog, UI recovery and sidebar/footer layout. Updated visual evidence is under `docs/verification/screenshots/`. |

No Python scientific engine source was modified. Python integration tests exercise
the existing local API, not the scientific validity of its model. Physical
keyboard/mouse checks, complete localization, accessibility and artistic
approval remain manual work.
