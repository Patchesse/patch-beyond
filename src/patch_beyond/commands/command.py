"""Validated, structured virtual command records."""

import math
from collections.abc import Mapping
from dataclasses import dataclass, field
from enum import Enum
from types import MappingProxyType

from patch_beyond.simulation.clock import (
    nanoseconds_to_seconds,
    seconds_to_nanoseconds,
)


def _freeze_json_value(value: object) -> object:
    if value is None or isinstance(value, (str, bool, int)):
        return value
    if isinstance(value, float):
        if not math.isfinite(value):
            raise ValueError("Command parameters cannot contain non-finite numbers.")
        return value
    if isinstance(value, Mapping):
        if any(not isinstance(key, str) for key in value):
            raise TypeError("Command parameter keys must be strings.")
        return MappingProxyType(
            {key: _freeze_json_value(item) for key, item in value.items()}
        )
    if isinstance(value, (list, tuple)):
        return tuple(_freeze_json_value(item) for item in value)
    raise TypeError("Command parameters must contain JSON-compatible values.")


def _json_value(value: object) -> object:
    if value is None or isinstance(value, (str, bool, int)):
        return value
    if isinstance(value, float):
        if not math.isfinite(value):
            raise ValueError("Command results cannot contain non-finite numbers.")
        return value
    if isinstance(value, Enum):
        return value.value
    if isinstance(value, Mapping):
        return {str(key): _json_value(item) for key, item in value.items()}
    if isinstance(value, (tuple, list)):
        return [_json_value(item) for item in value]
    raise TypeError(f"Value of type {type(value).__name__} is not JSON-compatible.")


@dataclass(frozen=True)
class Command:
    command_id: str
    command_type: str
    parameters: Mapping[str, object]
    sent_time_s: float
    sent_time_ns: int = field(init=False)

    def __post_init__(self) -> None:
        if not isinstance(self.command_id, str) or not self.command_id.strip():
            raise ValueError("command_id must be a non-empty string.")
        if not isinstance(self.command_type, str) or not self.command_type.strip():
            raise ValueError("command_type must be a non-empty string.")
        if not isinstance(self.parameters, Mapping):
            raise TypeError("parameters must be a mapping.")
        frozen_parameters = _freeze_json_value(self.parameters)
        if not isinstance(frozen_parameters, Mapping):
            raise TypeError("parameters must be a mapping.")
        object.__setattr__(self, "parameters", frozen_parameters)
        sent_time_ns = seconds_to_nanoseconds(self.sent_time_s, name="sent_time_s")
        object.__setattr__(self, "sent_time_ns", sent_time_ns)
        object.__setattr__(self, "sent_time_s", nanoseconds_to_seconds(sent_time_ns))

    def to_dict(self) -> dict[str, object]:
        return {
            "command_id": self.command_id,
            "command_type": self.command_type,
            "parameters": _json_value(self.parameters),
            "sent_time_s": self.sent_time_s,
        }


@dataclass(frozen=True)
class CommandResult:
    command_id: str
    accepted: bool
    message: str
    data: Mapping[str, object] = field(default_factory=dict)
    error: str | None = None

    def to_dict(self) -> dict[str, object]:
        return {
            "command_id": self.command_id,
            "accepted": self.accepted,
            "message": self.message,
            "data": _json_value(self.data),
            "error": self.error,
        }
