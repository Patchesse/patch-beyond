# Physical Units and Constants

**Project:** PATCH Beyond | **Module:** A.1 | **Requirements identifier from brief:** ERS-001 v0.6

## Objective

Establish consistent physical units for the Phase A scientific simulation
engine. ERS-001 v0.6 was not available in the local checkout; this record uses
the explicit unit requirements in the project brief.

## Unit Policy

Internal physical calculations use SI units where applicable. Distance is
stored in meters and time is represented at the event timeline as integer
nanoseconds. Public APIs accept and return seconds as finite floating-point
values. No dimensional type library is used.

Distance: meters (m).
Time: seconds (s).
Velocity: meters per second (m/s).

## Physical Constants

| Constant | Value | Unit |
|---|---:|---|
| Speed of light in vacuum (`SPEED_OF_LIGHT_M_S`) | 299792458 | m/s |
| Meters per kilometer (`METERS_PER_KILOMETER`) | 1000 | m/km |

## Input Constraints

Distance values must be finite and non-negative. Conversion results and
propagation durations are checked for finiteness. Invalid physical inputs are
rejected rather than silently clamped.

Conversions must reject non-finite results.

## Numerical Representation

Floating-point arithmetic is used for distance conversions and the pure
light-time equations. The discrete event timeline converts seconds to integer
nanoseconds using decimal parsing of the input representation and
round-half-to-even. See `simulation-clock.md` for limits and edge cases.

Numerical tolerances must be defined for each scientific
model and verification case.

## Limitations

This module provides scalar distance conversions only. It does not implement
dimensional type checking. Signal propagation is implemented separately in
`communications/latency.py`.

## Requirements Traceability

- RF-003: foundational support; latency is in `communications/latency.py`.
- RNF-004: foundational support.
- RNF-005: foundational support.
- RNF-008: foundational support.

## References

- ERS-001 v0.6, Section 6.2 (reference carried forward from the existing A.1
  note; not independently verified because the document was unavailable).
- NIST Fundamental Physical Constants:
  https://physics.nist.gov/cuu/Constants/

The URL above is present in the repository's source inventory. It was not
accessed during this implementation, so this document does not claim a fresh
NIST review. The numerical value is the exact value stated in the project
brief and existing A.1 source.
