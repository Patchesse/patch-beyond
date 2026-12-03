# Changelog

Changes for the project are recorded here. This file does not imply a formal
release or approval of the draft ERS.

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
