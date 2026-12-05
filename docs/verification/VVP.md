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
| Operations Notebook | `--script res://tests/operations_notebook_test.gd` | PASS: categories, search, duplicate suppression, opening/removal, and ConfigFile persistence. |
| Functional UI/API | `--script res://tests/phase_b_functional_test.gd` with a fresh API process | PASS: tutorial actions, menu/settings/rebinding, focus/Escape, F1–F4, station prompts, pause/time scales, command search/manual typing, 2.25 s telemetry and reset; tutorial review preserves an active 1/8 mission session and time. |
| Guided Mission 00 | `--script res://tests/guided_mission_test.gd -- --capture-training` in Godot GUI with a fresh API process | PASS: MCC Start/Resume, Python-confirmed telemetry and 2.25 s round trip, 8/8 objectives, door traversal/collisions, optional NAV, results/review/reset; generated the training captures. |
| Rendered visual capture | `--script res://tests/visual_capture_test.gd` in Godot GUI | PASS: tutorial, main and notebook at five window sizes; fullscreen; station identity/destination overlap, square keycap, spacecraft text separation, alternate timing/distance, menus and reset. Selected station captures were inspected. |
| Python Phase A/B regression | `.\.venv\Scripts\python.exe -m pytest -q` with permission for loopback | PASS: 90 tests in 7.54 s. |
| Python quality gates | `pip check`; Ruff format/check; `mypy src`; `python -m patch_beyond` | PASS: dependencies clean, 44 files formatted, lint clean, 31 source files typed, CLI response at 2.25 s. |
| Graphical startup observation | Godot GUI at default resolution with a fresh API service | Observed room, player, stations, HUD, and compact controls guide. Connect displayed live paused time, scale, pending count, and mission status; menu and mission view displayed the same backend state. Continuous physical input, alternative displays, and accessibility remain pending. |

The first run without local socket/file permissions reported environment
restrictions. Repeating pytest with loopback access and Godot import with
local write permission completed all checks successfully. These runs do not
replace the physical keyboard, mouse, localization, color-contrast and
accessibility checks in `docs/verification/manual-gameplay-checklist.md`.
