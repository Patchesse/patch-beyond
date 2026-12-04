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
`client/godot/` project. No Godot executable was detected in this development
environment, so its exact version, headless import, and graphical behavior
remain unverified.

From Git Bash, after installing the Python project and making Godot available
on `PATH`:

```bash
bash scripts/launch-phase-b.sh
```

Set `GODOT_BIN` to an executable path if the Godot binary is not named `godot`
or is not on `PATH`. Set `PATCH_BEYOND_API_PORT` to use another port. The
script starts Python, opens the Godot project, and stops Python when Godot
exits.

To start the processes separately:

```bash
python -m patch_beyond.api --port 8765
```

```bash
godot --path client/godot
```

See [`docs/architecture/godot-architecture.md`](docs/architecture/godot-architecture.md)
for the scene responsibilities and manual verification steps in
[`docs/research/phase-b-report.md`](docs/research/phase-b-report.md).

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

Godot checks, when the engine is installed, can be run headlessly:

```bash
godot --headless --path client/godot --editor --quit
godot --headless --path client/godot --quit-after 5
```

The reports distinguish source and API tests from Godot engine or visual
verification. See [`docs/verification/VVP.md`](docs/verification/VVP.md) and
[`docs/verification/RTM.md`](docs/verification/RTM.md).

## Requirements and limitations

The requested `ERS-001_PATCH_Beyond_v0.6.docx` was not present in the local
checkout or the pasted request. The requirement matrix therefore maps only
the identifiers and descriptions supplied in the request. The separate
`docs/requirements/SRS.md` is a draft, not a substitute for ERS-001.

The simulation uses a fixed-distance vacuum light-time model. It does not
reconstruct Voyager 1 hardware, original firmware, historical telemetry, or
the 2023–2024 FDS recovery. The local API keeps one volatile in-memory session;
full save/restore is out of scope.
