# Research and Engineering Roadmap

This roadmap records project intent, not approved requirements. ERS-001 v0.6
was not available locally; the phase descriptions below reflect the explicit
project brief and must be reconciled with the approved ERS before formal
baselining.

## Phase A — Scientific simulation engine

**Status:** Core implementation and local verification completed; source audit,
full session persistence, and several requirement areas remain partial.

- SI constants and scalar distance conversions.
- Ideal fixed-distance signal latency.
- Nanosecond virtual clock and deterministic discrete-event engine.
- Generic spacecraft state, allow-listed virtual commands, in-process
  communication, and provenance-labelled simulated telemetry.
- Offline deterministic CLI demonstration and JSON output.

See `phase-a-report.md`, `../verification/RTM.md`, and `../verification/VVP.md`.

## Phase B — Interface and session workflow

The brief places a Godot 2D interface and local training workflow beyond the
current implementation. Before implementation, define the UI-to-engine
application boundary, individual session lifecycle, and versioned session
save/restore behavior. Do not add a GUI dependency to the scientific core.

## Phase C — Mission-specific reconstruction

The brief identifies Voyager 1 and its 2023–2024 Flight Data Subsystem
recovery as the first planned historical scenario. A reconstruction requires
authoritative source documents, data provenance, uncertainty treatment, and
reviewed validation cases. No Voyager-specific model is present in Phase A.

## Deferred

Orbital dynamics, thermal and power systems, persistence beyond a versioned
JSON result, network services, multiplayer, operational spacecraft links,
and exact FDS emulation remain outside Phase A.
