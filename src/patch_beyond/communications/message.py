"""Structured in-process communication messages."""

from collections.abc import Mapping
from dataclasses import dataclass, field
from types import MappingProxyType

from patch_beyond.simulation.clock import (
    nanoseconds_to_seconds,
    seconds_to_nanoseconds,
)


@dataclass(frozen=True)
class Message:
    message_id: str
    message_type: str
    source: str
    destination: str
    created_time_s: float
    payload: Mapping[str, object]
    created_time_ns: int = field(init=False)

    def __post_init__(self) -> None:
        for name, value in (
            ("message_id", self.message_id),
            ("message_type", self.message_type),
            ("source", self.source),
            ("destination", self.destination),
        ):
            if not isinstance(value, str) or not value.strip():
                raise ValueError(f"{name} must be a non-empty string.")
        if not isinstance(self.payload, Mapping):
            raise TypeError("payload must be a mapping.")
        time_ns = seconds_to_nanoseconds(self.created_time_s, name="created_time_s")
        object.__setattr__(self, "created_time_ns", time_ns)
        object.__setattr__(self, "created_time_s", nanoseconds_to_seconds(time_ns))
        object.__setattr__(self, "payload", MappingProxyType(dict(self.payload)))

    def to_dict(self) -> dict[str, object]:
        return {
            "message_id": self.message_id,
            "message_type": self.message_type,
            "source": self.source,
            "destination": self.destination,
            "created_time_s": self.created_time_s,
            "payload": dict(self.payload),
        }
