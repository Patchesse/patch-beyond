# Verification and Validation Plan — Phase A

This document records checks applicable to the Phase A implementation. The
ERS-001 v0.6 source document was unavailable locally; the check names and IDs
below come from the explicit project brief, not an independent review of the
full ERS. No external scientific references were accessed during this work.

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
