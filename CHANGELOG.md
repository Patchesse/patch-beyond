# Changelog

Changes for the project are recorded here. This file does not imply a formal
release or approval of the draft ERS.

## Unreleased — Phase B interactive environment

- Added a loopback-only Python JSON API adapter over the existing simulation
  engine, with session tokens, structured validation errors, serialized
  access, command idempotency keys, event stepping, and simulated telemetry.
- Added engine real-time advancement that applies the selected time scale and
  processes events at their existing scheduled nanosecond times.
- Evaluated FastAPI and chose a standard-library HTTP server to preserve the
  no-runtime-dependency and offline goals for this small local adapter.
- Added a Godot 4 Compatibility-renderer project with a fictional top-down
  room, temporary Patchesse placeholder, interactive console stations,
  reusable HTTP client, time controls, virtual terminal, and telemetry view.
- Added API, Godot architecture, startup, verification, and decision records.
- Recorded that Godot and ERS-001 were not locally available; graphical and
  headless Godot verification remain pending.

## Unreleased — Phase A scientific simulation engine

- Preserved and verified the A.1 SI constants and distance conversions.
- Added ideal one-way and round-trip electromagnetic signal travel time.
- Added an integer-nanosecond virtual clock and deterministic discrete-event
  engine with stable priority ordering and same-time event-loop protection.
- Added a generic operational spacecraft state and explicit virtual command
  registry with validation before state changes.
- Added event-driven, in-process command and response propagation and simulated
  telemetry with provenance and model-version metadata.
- Added the offline `python -m patch_beyond` demonstration with configurable
  distance and processing duration and JSON output options.
- Added unit, integration, reproducibility, and static isolation checks and
  Phase A architecture, verification, traceability, risk, and research docs.
- Recorded that ERS-001 v0.6 was not available locally; no claim is made that
  the full draft specification or scientific source inventory was reviewed.
