# Virtual Simulation Clock

**Project:** PATCH Beyond | **Module:** A.3 | **Requirements identifier from brief:** ERS-001 v0.6

## Representation decision

The clock stores simulated instants and elapsed real durations as signed
Python integers in nanoseconds. This gives exact ordering and addition at the
chosen 1 ns resolution and avoids cumulative binary floating-point addition
inside the event loop. Public methods accept seconds for clarity and
interoperability.

Seconds are converted through `Decimal(str(value))` and quantized to the
nearest nanosecond using round-half-to-even. A duration below 0.5 ns rounds to
zero; an exact 0.5 ns tie rounds to the even integer zero, while 1.5 ns rounds
to 2 ns. Inputs must be finite and non-negative. Values that cannot be
represented as finite float seconds when exposed by the public API are
rejected. Internal `now_ns` remains an integer; `now_s` is a float view and
may not distinguish adjacent nanoseconds at extremely large times.

The communication link applies a separate conservative rule: physical
propagation and configured processing durations are rounded upward to the
next nanosecond for event scheduling. This may make receipt slightly late
(less than one nanosecond per scheduled duration), but cannot make it early.

## API behavior

- `advance_by(seconds)` advances simulated time directly and returns the new
  simulated time. While paused, it validates the input but leaves simulated
  time unchanged.
- `advance_real_time(real_seconds)` accounts only for the supplied real-time
  duration and scales the corresponding simulation increment by the positive
  acceleration factor. It never reads a system clock and never sleeps. While
  paused, it accumulates real elapsed duration but does not advance simulated
  time.
- `pause()` and `resume()` change the pause flag without changing either time
  counter.
- The acceleration factor applies only to `advance_real_time`; it does not
  alter physical constants or event timestamps.
- `SimulationEngine.run()` and `run_until()` stop while paused. An explicit
  `process_next_event()` call is treated as a debugger-style single step and
  may process exactly one event while paused. The clock remains paused after
  that step. Queue/session persistence and restoring a paused run are not
  implemented.

## Verification

Tests cover pause/resume, direct advance, acceleration, real-vs-simulated
elapsed time, invalid inputs, sub-nanosecond rounding, overflow without
partial mutation, and engine advancement to an event or requested target.
