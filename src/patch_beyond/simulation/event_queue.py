"""Stable priority queue for virtual simulation events."""

import heapq
from collections.abc import Mapping

from patch_beyond.simulation.clock import (
    nanoseconds_to_seconds,
    seconds_to_nanoseconds,
)
from patch_beyond.simulation.event import Event, freeze_payload


class EventQueue:
    """Heap ordered by time, lower numeric priority, and insertion sequence."""

    def __init__(self) -> None:
        self._heap: list[tuple[int, int, int, Event]] = []
        self._next_sequence = 0
        self._known_ids: set[str] = set()

    def schedule(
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
        return self.schedule_at_ns(
            event_type,
            scheduled_time_ns,
            payload,
            priority=priority,
            event_id=event_id,
        )

    def schedule_at_ns(
        self,
        event_type: str,
        scheduled_time_ns: int,
        payload: Mapping[str, object] | None = None,
        *,
        priority: int = 0,
        event_id: str | None = None,
    ) -> Event:
        if not isinstance(event_type, str) or not event_type.strip():
            raise ValueError("event_type must be a non-empty string.")
        if isinstance(scheduled_time_ns, bool) or not isinstance(
            scheduled_time_ns, int
        ):
            raise TypeError("scheduled_time_ns must be an integer.")
        if scheduled_time_ns < 0:
            raise ValueError("scheduled_time_ns must be non-negative.")
        nanoseconds_to_seconds(scheduled_time_ns)
        if isinstance(priority, bool) or not isinstance(priority, int):
            raise TypeError("priority must be an integer.")
        sequence = self._next_sequence
        selected_id = event_id if event_id is not None else f"event-{sequence + 1:06d}"
        if not isinstance(selected_id, str) or not selected_id.strip():
            raise ValueError("event_id must be a non-empty string.")
        if selected_id in self._known_ids:
            raise ValueError(f"Duplicate event_id: {selected_id}")
        event = Event(
            event_id=selected_id,
            event_type=event_type,
            scheduled_time_ns=scheduled_time_ns,
            priority=priority,
            sequence=sequence,
            payload=freeze_payload(payload),
        )
        self._next_sequence += 1
        self._known_ids.add(selected_id)
        heapq.heappush(
            self._heap,
            (event.scheduled_time_ns, event.priority, event.sequence, event),
        )
        return event

    def peek(self) -> Event | None:
        return self._heap[0][3] if self._heap else None

    def pop(self) -> Event | None:
        return heapq.heappop(self._heap)[3] if self._heap else None

    @property
    def pending_events(self) -> tuple[Event, ...]:
        return tuple(item[3] for item in sorted(self._heap, key=lambda item: item[:3]))

    def __len__(self) -> int:
        return len(self._heap)

    @property
    def is_empty(self) -> bool:
        return not self._heap
