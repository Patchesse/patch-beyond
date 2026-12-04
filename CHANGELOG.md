# Changelog

Changes for the project are recorded here. This file does not imply a formal
release or approval of the draft ERS.

## Unreleased — Phase B gameplay and UI stabilization

- Centralized gameplay/shortcut input, persisted bindings and display
  preferences, blocked gameplay input while typing, and made Escape close the
  active panel before opening or closing the menu.
- Reworked the HUD for the 960×640 default with separate simulation/navigation
  rows, live API state, configured control labels, and nearby-station prompts.
- Completed menu, help, controls, settings, confirmed reset, dynamic command
  catalog, terminal autocomplete/history, and telemetry lifecycle status.
- Added the Python-backed command catalog and aligned the API time-scale
  maximum with the required 10000x preset; scientific engine calculations
  were not changed.
- Added live-scene movement and UI/API regression scripts and Phase B gameplay,
  control-matrix, manual-checklist, and stabilization documentation.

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
- Recorded that ERS-001 was not locally available. Godot 4.7.2 was later
  located and verified during the Phase B stabilization documented below.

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
