# PATCH Beyond

**Platform for Aerospace Training, Computing and Hypothesis Testing** —
**Knowledge beyond boundaries.**

PATCH Beyond is an independent educational and research project. Phase A
provides an offline Python simulation engine for a generic virtual spacecraft.
It is not affiliated with NASA, JPL, ESA, or another space agency. It is not
flight-qualified and must never be used to send commands to operational
spacecraft.

## Phase A demonstration

The simulation models ideal light travel time over a fixed distance, a
nanosecond-resolution virtual clock, deterministic discrete events, a generic
spacecraft state, allow-listed virtual commands, and explicitly simulated
telemetry. It contains no network client or external communication path.

Run the default scenario from the repository root:

```bash
python -m patch_beyond
```

Set link distance and simulated command-processing duration:

```bash
python -m patch_beyond --distance-km 299792.458 --processing-seconds 0.25
```

Write the full result as JSON to stdout or a file:

```bash
python -m patch_beyond --json
python -m patch_beyond --json-output phase-a-result.json
```

The demonstration is deterministic for the same inputs and model version. Its
default distance produces a one-way light time of 1 second; with 0.25 seconds
of processing, the response returns at simulated time 2.25 seconds. These are
simulation results, not measured Voyager 1 telemetry.

## Development

The project targets Python 3.13 and has no runtime third-party dependencies.
Development tools are pinned in `requirements-dev.lock`. From an activated
virtual environment, run:

```bash
python -m pip check
python -m ruff format --check src tests
python -m ruff check src tests
python -m mypy src
python -m pytest -v
python -m patch_beyond
```

## Scope and limitations

The spacecraft model is generic and educational. It does not reproduce
Voyager 1 hardware or its Flight Data Subsystem. The signal model assumes a
fixed distance and ideal propagation in vacuum. The project does not yet save
or restore complete sessions, model orbital motion, or provide a GUI.

ERS-001 v0.6 is named by the project brief but was not present in the local
repository. The implementation and traceability documents therefore use only
the explicit Phase A requirements supplied with that brief. The repository's
`docs/requirements/SRS.md` is a separate proposed draft and was not treated as
a replacement. See `docs/research/phase-a-report.md` for verification status
and residual limitations.
