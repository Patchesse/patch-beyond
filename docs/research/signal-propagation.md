# Electromagnetic Signal Propagation

**Project:** PATCH Beyond | **Module:** A.2 | **Requirements identifier from brief:** ERS-001 v0.6

## Model

For a fixed distance `distance_m` in meters and the exact project constant
`SPEED_OF_LIGHT_M_S = 299792458 m/s`, the ideal one-way light time is:

```text
OWLT = distance_m / SPEED_OF_LIGHT_M_S
```

The modeled round trip includes an explicit non-negative processing duration:

```text
RTT = 2 * OWLT + processing_s
```

The functions `one_way_light_time_s()` and `round_trip_time_s()` return seconds.
They reject negative, NaN, infinite, and non-numeric inputs. They do not round
the returned scientific calculation; conversion to the simulation's
nanosecond event timeline is a separate boundary operation.
The event-driven link rounds each one-way propagation and processing duration
upward to a whole nanosecond so quantization cannot deliver a response early.

## Assumptions and limits

- Distance is fixed during a scenario.
- Propagation is ideal and in vacuum.
- Inputs use SI units.
- No orbital motion, changing line of sight, attenuation, noise, relativistic
  effects, or communication protocol behavior is modeled.
- A configured processing duration is an abstract simulation input, not a
  measured property of a real spacecraft.

At `299792.458 km`, the one-way time is exactly 1 second for the project
constant. The V-01 test accepts an absolute tolerance of 0.001 seconds as
specified in the brief.

## Verification and provenance

Unit tests cover V-01, round-trip processing, zero distance, invalid values,
and finite results. No external source was accessed for this implementation.
The listed NIST and NASA/JPL resources remain source leads, not evidence of a
completed source audit. This model does not supply or reproduce Voyager 1
telemetry.
