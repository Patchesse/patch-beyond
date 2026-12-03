"""Event records for deterministic discrete-event simulation."""

from collections.abc import Mapping
from dataclasses import dataclass
from types import MappingProxyType

from patch_beyond.simulation.clock import nanoseconds_to_seconds


@dataclass(frozen=True)
class Event:
    event_id: str
    event_type: str
    scheduled_time_ns: int
    priority: int
    sequence: int
    payload: Mapping[str, object]

    @property
    def scheduled_time_s(self) -> float:
        return nanoseconds_to_seconds(self.scheduled_time_ns)

    def to_dict(self) -> dict[str, object]:
        return {
            "event_id": self.event_id,
            "event_type": self.event_type,
            "scheduled_time_s": self.scheduled_time_s,
            "priority": self.priority,
            "sequence": self.sequence,
            "payload": dict(self.payload),
        }


def freeze_payload(payload: Mapping[str, object] | None) -> Mapping[str, object]:
    """Copy the top-level payload so later caller edits cannot change an event."""
    if payload is None:
        return MappingProxyType({})
    if not isinstance(payload, Mapping):
        raise TypeError("Event payload must be a mapping.")
    if any(not isinstance(key, str) for key in payload):
        raise TypeError("Event payload keys must be strings.")
    return MappingProxyType(dict(payload))
