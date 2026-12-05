# PATCH Beyond

**Platform for Aerospace Training, Computing and Hypothesis Testing** — **Knowledge beyond boundaries.**

PATCH Beyond is an independent educational and scientific simulation
platform. It is not affiliated with NASA, JPL, ESA, or another space agency.
It is not flight-qualified and must never be used to command operational
spacecraft.

## Phase B prototype

Phase B adds a desktop-first Godot 4 project in `client/godot/` and a
loopback-only HTTP adapter around the Phase A Python simulation engine. Python
remains authoritative for virtual spacecraft state, commands, event ordering,
signal latency, and telemetry. Godot is responsible for movement, station
interaction, time controls, command input, and display.

The first room is fictional. Patchesse and the consoles are original temporary
geometric placeholders, not final art or NASA/JPL facility reconstructions.
The room models no Voyager hardware. Every measurement shown in the dashboard
comes from the generic simulated engine and is labelled with its provenance.

## Phase A simulation

The engine models ideal light travel time over a fixed distance, an
integer-nanosecond virtual clock, deterministic discrete events, a generic
spacecraft state, allow-listed virtual commands, and explicitly simulated
telemetry. The CLI remains usable without Godot or the HTTP service.

Run the demonstration from the repository root:

```bash
python -m patch_beyond
```

Set distance and simulated command-processing duration:

```bash
python -m patch_beyond --distance-km 299792.458 --processing-seconds 0.25
```

Write the complete result as JSON:

```bash
python -m patch_beyond --json
python -m patch_beyond --json-output phase-a-result.json
```

The default demonstration uses a one-way light time of 1 second and a
0.25-second processing interval; the response returns at simulated time
2.25 seconds. These are simulation results, not Voyager measurements.

## Python API

Start the local service on its default port:

```bash
python -m patch_beyond.api
```

Choose another local port:

```bash
python -m patch_beyond.api --port 8766
```

The server accepts only `127.0.0.1` and uses the Python standard library. The
first reset initializes an in-memory session and returns a bearer token.
`GET /health` is unauthenticated; other API routes use the session token. The
service supports pause, resume, real-time-scaled advancement, event stepping,
time-scale changes, the engine's existing virtual commands, simulated
telemetry, and event history. It does not execute shell commands or arbitrary
Python code.

The full request/response schema, authentication rules, and timing behavior
are documented in [`docs/api/local-api-contract.md`](docs/api/local-api-contract.md).
FastAPI was evaluated and not adopted; the decision is recorded in
[`docs/architecture/decisions/ADR-001-local-api.md`](docs/architecture/decisions/ADR-001-local-api.md).

## Godot client

The Godot project selects the Compatibility renderer and loads the
`client/godot/` project. Godot 4.7.2 is installed at
`C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe`. Phase B has headless movement
and UI/API integration tests; see the stabilization report and manual
checklist to distinguish automated evidence from visual review.

From Git Bash, after installing the Python project and making Godot available
on `PATH`:

```bash
bash scripts/launch-phase-b.sh
```

Set `GODOT_BIN` to an executable path if the Godot binary is not named `godot`
or is not on `PATH`. Set `PATCH_BEYOND_API_PORT` to use another port. The
script starts Python, opens the Godot project, and stops Python when Godot
exits.

In the game, finish or skip the welcome tutorial, connect the local API if
needed, then press **E** beside **MCC-01** and choose **Start Mission**. The
mission will remain available until you confirm that action. Use **F1** for
help and **J** for the searchable Operations Notebook.

On Windows, start the API in one PowerShell terminal at the repository root:

```powershell
python -m patch_beyond.api --port 8765
```

In a second PowerShell terminal, also at the repository root:

```powershell
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe" --path ".\client\godot"
```

The relative project path works from the repository root. From another
directory, use the absolute path:

```powershell
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe" --path "C:\Users\patch\Documents\patch-beyond\client\godot"
```

To start the processes separately:

```bash
python -m patch_beyond.api --port 8765
```

```bash
godot --path client/godot
```

See [`docs/architecture/godot-architecture.md`](docs/architecture/godot-architecture.md)
for scene responsibilities, [`docs/gameplay/controls.md`](docs/gameplay/controls.md)
for the keyboard map, and [`docs/verification/manual-gameplay-checklist.md`](docs/verification/manual-gameplay-checklist.md)
for remaining visual/manual checks. Current findings and executed results are
in [`docs/research/phase-b-stabilization-report.md`](docs/research/phase-b-stabilization-report.md).

## Development and verification

The project targets Python 3.13 and has no Python runtime third-party
dependencies. Development tools are pinned in `requirements-dev.lock`. With
the virtual environment active, run:

```bash
python -m pip check
python -m ruff format --check src tests
python -m ruff check src tests
python -m mypy src
python -m pytest -v
python -m patch_beyond
```

Godot engine checks can be run headlessly:

```bash
godot --headless --path client/godot --editor --quit
godot --headless --path client/godot --quit-after 5
```

The project includes live-scene GDScript regressions for movement, UI/API,
Mission 00 and visual layout. Start a **fresh** Python API process for each
integration test because the service keeps one in-memory session and a new
Godot client cannot reattach to an existing token:

```powershell
$env:PATCH_BEYOND_API_PORT = "18789"
python -m patch_beyond.api --port 18789
```

In another terminal at the repository root, run:

```powershell
$env:PATCH_BEYOND_API_PORT = "18789"
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path ".\client\godot" --script "res://tests/movement_smoke_test.gd"
```

Restart the API on a clean port/session before each of these integration tests:

```powershell
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path ".\client\godot" --script "res://tests/phase_b_functional_test.gd"
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path ".\client\godot" --script "res://tests/guided_mission_test.gd"
```

Mission progress can be tested without starting the API. The visual test opens
the project window and saves screenshots under `docs/verification/screenshots/`:

```powershell
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path ".\client\godot" --script "res://tests/mission_progress_test.gd"
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe" --path ".\client\godot" --script "res://tests/visual_capture_test.gd"
```

For refreshed Mission 00 screenshots with a real Python response, start a fresh
API in one terminal and run the guided test in graphical mode from another.
Do not use `--headless` with `--capture-training`; those captures wait for a
rendered frame:

```powershell
$env:PATCH_BEYOND_API_PORT = "18789"
python -m patch_beyond.api --port 18789
```

```powershell
$env:PATCH_BEYOND_API_PORT = "18789"
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --path ".\client\godot" --script "res://tests/guided_mission_test.gd" -- --capture-training
```

The reports distinguish Python/API tests, Godot headless tests, and remaining
visual/manual checks. See [`docs/verification/VVP.md`](docs/verification/VVP.md),
[`docs/verification/RTM.md`](docs/verification/RTM.md), and
[`docs/verification/ui-functional-matrix.md`](docs/verification/ui-functional-matrix.md).
For the new tutorial and progressive Mission 00 flow, see
[`docs/research/phase-b-intuitive-ux-report.md`](docs/research/phase-b-intuitive-ux-report.md).

## Requirements and limitations

The requested `ERS-001_PATCH_Beyond_v0.6.docx` was not present in the local
checkout or the pasted request. The requirement matrix therefore maps only
the identifiers and descriptions supplied in the request. The separate
`docs/requirements/SRS.md` is a draft, not a substitute for ERS-001.

The simulation uses a fixed-distance vacuum light-time model. It does not
reconstruct Voyager 1 hardware, original firmware, historical telemetry, or
the 2023–2024 FDS recovery. The local API keeps one volatile in-memory session;
full save/restore is out of scope.
