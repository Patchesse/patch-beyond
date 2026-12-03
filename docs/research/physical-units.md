# Physical Units and Constants

Project: PATCH Beyond
Module: A.1
Requirements specification: ERS-001 v0.6

## Objective

Establish consistent physical units for the scientific
simulation engine.

## Unit Policy

Internal calculations use SI units where applicable.

Distance: meters (m).
Time: seconds (s).
Velocity: meters per second (m/s).

## Physical Constants

| Constant | Value | Unit |
|---|---:|---|
| Speed of light in vacuum | 299792458 | m/s |
| Meters per kilometer | 1000 | m/km |

## Input Constraints

Distance values must be finite and non-negative.

Conversions must reject non-finite results.

## Numerical Representation

Floating-point arithmetic is used for distance conversions.

Numerical tolerances must be defined for each scientific
model and verification case.

## Limitations

The module provides scalar distance conversions only.

It does not implement dimensional type checking or
signal propagation.

## Requirements Traceability

- RF-003: foundational support.
- RNF-004: foundational support.
- RNF-005: foundational support.
- RNF-008: foundational support.

## References

- ERS-001 v0.6, Section 6.2.
- NIST Fundamental Physical Constants:
  https://physics.nist.gov/cuu/Constants/
