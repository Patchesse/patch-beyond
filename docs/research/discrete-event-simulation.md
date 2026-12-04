# Discrete-Event Simulation and Priority Queue

**Project:** PATCH Beyond | **Modules:** A.4 and A.5 | **Requirements identifier from brief:** ERS-001 v0.6

## Event model and ordering

An event carries a deterministic ID, event type, virtual instant in
nanoseconds, integer priority, insertion sequence, and a copied mapping of
handler data. Events are ordered lexicographically by:

```text
(scheduled_time_ns, priority, sequence)
```

Smaller numeric priority runs first. Events with the same time and priority
run in insertion order. Automatically assigned IDs derive from that same
monotonic sequence. Events at the current instant are allowed; events earlier
than current virtual time are rejected by the engine.

The queue uses Python `heapq`: insertion and removal are `O(log n)`, reading
the next event is `O(1)`, and the heap uses `O(n)` space for `n` pending
events. The queue also retains IDs already used during the run to reject
duplicates, so ID bookkeeping is `O(E)` for `E` total scheduled events.
Returning a sorted view of pending events costs `O(n log n)` and does not
mutate the queue.

## Engine policies

- Registered handlers receive the event and engine so they may schedule later
  work. A same-instant event is permitted.
- A handler exception consumes the event and creates a failed `EventRecord`
  with exception type and message. Processing continues with the next event.
- A missing handler is recorded as a failed event in the same way.
- The default maximum is 10,000 processed events at one virtual timestamp.
  Reaching the limit raises `EventLoopLimitError` before the next event is
  popped, leaving that event pending for inspection.
- `run_until(t)` processes events at or before `t` and advances to `t` if the
  clock remains unpaused. `run()` processes until the queue empties or pauses.
- Explicit `process_next_event()` processes a single next event even while
  paused, as described in `simulation-clock.md`.

Event records capture success or failure and processing time. The CLI result
contains deterministic event IDs, types, times, and statuses. It includes no
wall-clock timestamp or random identifier.

## Verification

Tests exercise insertion, extraction, peek, empty queue behavior, invalid
events, priority and sequence ties, payload copying, past-time rejection,
events created by handlers at the same instant, handler errors, pause
semantics, and loop-limit behavior.
