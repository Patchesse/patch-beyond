"""Deterministic discrete-event simulation engine."""

from collections.abc import Callable, Mapping
from dataclasses import dataclass

from patch_beyond.simulation.clock import (
    VirtualClock,
    nanoseconds_to_seconds,
    real_time_advance_nanoseconds,
    seconds_to_nanoseconds,
)
from patch_beyond.simulation.event import Event
from patch_beyond.simulation.event_queue import EventQueue

EventHandler = Callable[[Event, "SimulationEngine"], object]


class SimulationError(RuntimeError):
    """Base class for controlled simulation-engine failures."""


class EventLoopLimitError(SimulationError):
    """Raised when too many events execute at one virtual instant."""


@dataclass(frozen=True)
class EventRecord:
    event_id: str
    event_type: str
    scheduled_time_s: float
    processed_time_s: float
    status: str
    result: object | None = None
    error: str | None = None

    def to_dict(self) -> dict[str, object]:
        return {
            "event_id": self.event_id,
            "event_type": self.event_type,
            "scheduled_time_s": self.scheduled_time_s,
            "processed_time_s": self.processed_time_s,
            "status": self.status,
            "result": self.result,
            "error": self.error,
        }


class SimulationEngine:
    """Run registered event handlers against a manually advanced clock.

    Handler exceptions are recorded against the consumed event. The engine
    continues processing later events; callers can inspect ``event_records``.
    """

    def __init__(
        self,
        clock: VirtualClock | None = None,
        *,
        max_events_per_timestamp: int = 10_000,
    ) -> None:
        if (
            isinstance(max_events_per_timestamp, bool)
            or not isinstance(max_events_per_timestamp, int)
            or max_events_per_timestamp <= 0
        ):
            raise ValueError("max_events_per_timestamp must be a positive integer.")
        self.clock = clock if clock is not None else VirtualClock()
        self.event_queue = EventQueue()
        self._handlers: dict[str, EventHandler] = {}
        self._records: list[EventRecord] = []
        self._last_event_time_ns: int | None = None
        self._events_at_last_time = 0
        self.max_events_per_timestamp = max_events_per_timestamp

    @property
    def event_records(self) -> tuple[EventRecord, ...]:
        return tuple(self._records)

    @property
    def pending_events(self) -> tuple[Event, ...]:
        return self.event_queue.pending_events

    def register_handler(self, event_type: str, handler: EventHandler) -> None:
        if not isinstance(event_type, str) or not event_type.strip():
            raise ValueError("event_type must be a non-empty string.")
        if event_type in self._handlers:
            raise ValueError(f"A handler is already registered for {event_type}.")
        self._handlers[event_type] = handler

    def schedule_event(
        self,
        event_type: str,
        scheduled_time_s: float,
        payload: Mapping[str, object] | None = None,
        *,
        priority: int = 0,
        event_id: str | None = None,
    ) -> Event:
        scheduled_time_ns = seconds_to_nanoseconds(
            scheduled_time_s, name="scheduled_time_s"
        )
        return self.schedule_event_at_ns(
            event_type,
            scheduled_time_ns,
            payload,
            priority=priority,
            event_id=event_id,
        )

    def schedule_event_at_ns(
        self,
        event_type: str,
        scheduled_time_ns: int,
        payload: Mapping[str, object] | None = None,
        *,
        priority: int = 0,
        event_id: str | None = None,
    ) -> Event:
        if scheduled_time_ns < self.clock.now_ns:
            raise ValueError("Events cannot be scheduled in the virtual past.")
        return self.event_queue.schedule_at_ns(
            event_type,
            scheduled_time_ns,
            payload,
            priority=priority,
            event_id=event_id,
        )

    def process_next_event(self) -> EventRecord | None:
        """Explicitly process one event, including a single step while paused."""
        return self._process_next_event(allow_while_paused=True)

    def run_until(self, target_time_s: float) -> tuple[EventRecord, ...]:
        """Process through a target time; a paused clock makes this a no-op."""
        target_ns = seconds_to_nanoseconds(target_time_s, name="target_time_s")
        return self.run_until_ns(target_ns)

    def run_until_ns(self, target_time_ns: int) -> tuple[EventRecord, ...]:
        """Process through an exact integer-nanosecond target time."""
        if isinstance(target_time_ns, bool) or not isinstance(target_time_ns, int):
            raise TypeError("target_time_ns must be an integer.")
        if target_time_ns < 0:
            raise ValueError("target_time_ns must be non-negative.")
        nanoseconds_to_seconds(target_time_ns)
        target_ns = target_time_ns
        if target_ns < self.clock.now_ns:
            raise ValueError("Target time cannot be before the current virtual time.")
        if self.clock.is_paused:
            return ()
        records: list[EventRecord] = []
        while (event := self.event_queue.peek()) is not None:
            if self.clock.is_paused:
                break
            if event.scheduled_time_ns > target_ns:
                break
            record = self._process_next_event(allow_while_paused=False)
            if record is not None:
                records.append(record)
        self.clock._advance_to_ns(target_ns)
        return tuple(records)

    def advance_real_time(self, real_duration_s: float) -> tuple[EventRecord, ...]:
        """Advance from a supplied real duration and process due events.

        The acceleration factor scales the target virtual time. Events still
        execute at their scheduled nanosecond timestamps, independent of how
        frequently a caller supplies real-time updates. While paused, this
        records supplied real time but leaves virtual time and the queue alone.
        """
        real_ns, simulated_ns = real_time_advance_nanoseconds(
            real_duration_s, self.clock.acceleration_factor
        )
        if self.clock.is_paused:
            self.clock._record_real_elapsed_ns(real_ns)
            return ()
        target_ns = self.clock.now_ns + simulated_ns
        nanoseconds_to_seconds(target_ns)
        self.clock._record_real_elapsed_ns(real_ns)
        return self.run_until_ns(target_ns)

    def run(self) -> tuple[EventRecord, ...]:
        """Process pending events until the queue is empty or the clock pauses."""
        if self.clock.is_paused:
            return ()
        records: list[EventRecord] = []
        while not self.event_queue.is_empty and not self.clock.is_paused:
            record = self._process_next_event(allow_while_paused=False)
            if record is not None:
                records.append(record)
        return tuple(records)

    def _process_next_event(self, *, allow_while_paused: bool) -> EventRecord | None:
        event = self.event_queue.peek()
        if event is None:
            return None
        if event.scheduled_time_ns < self.clock.now_ns:
            raise SimulationError("The event queue contains an event in the past.")
        if (
            event.scheduled_time_ns == self._last_event_time_ns
            and self._events_at_last_time >= self.max_events_per_timestamp
        ):
            raise EventLoopLimitError(
                "Maximum events per virtual timestamp exceeded at "
                f"{nanoseconds_to_seconds(event.scheduled_time_ns)} s."
            )
        popped = self.event_queue.pop()
        if popped is None:
            return None
        event = popped
        self.clock._advance_to_ns(
            event.scheduled_time_ns, while_paused=allow_while_paused
        )
        if event.scheduled_time_ns == self._last_event_time_ns:
            self._events_at_last_time += 1
        else:
            self._last_event_time_ns = event.scheduled_time_ns
            self._events_at_last_time = 1
        try:
            handler = self._handlers[event.event_type]
            result = handler(event, self)
        except Exception as exc:
            record = EventRecord(
                event_id=event.event_id,
                event_type=event.event_type,
                scheduled_time_s=event.scheduled_time_s,
                processed_time_s=self.clock.now_s,
                status="failed",
                error=f"{type(exc).__name__}: {exc}",
            )
        else:
            record = EventRecord(
                event_id=event.event_id,
                event_type=event.event_type,
                scheduled_time_s=event.scheduled_time_s,
                processed_time_s=self.clock.now_s,
                status="processed",
                result=result,
            )
        self._records.append(record)
        return record
