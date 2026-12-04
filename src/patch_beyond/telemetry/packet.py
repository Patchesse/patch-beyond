"""Versioned, provenance-labelled simulated telemetry records."""

import math
from dataclasses import dataclass, field
from enum import StrEnum

from patch_beyond import MODEL_VERSION
from patch_beyond.simulation.clock import (
    nanoseconds_to_seconds,
    seconds_to_nanoseconds,
)


class Provenance(StrEnum):
    DOCUMENTED = "Documented"
    CALCULATED = "Calculated"
    ESTIMATED = "Estimated"
    SIMULATED = "Simulated"
    UNKNOWN = "Unknown"


TelemetryValue = str | int | float | bool | None


@dataclass(frozen=True)
class TelemetryMeasurement:
    measurement_id: str
    name: str
    value: TelemetryValue
    unit: str
    generated_time_s: float
    origin: str
    provenance: Provenance
    model_version: str = MODEL_VERSION
    generated_time_ns: int = field(init=False)

    def __post_init__(self) -> None:
        for field_name, value in (
            ("measurement_id", self.measurement_id),
            ("name", self.name),
            ("unit", self.unit),
            ("origin", self.origin),
            ("model_version", self.model_version),
        ):
            if not isinstance(value, str) or not value.strip():
                raise ValueError(f"{field_name} must be a non-empty string.")
        if not isinstance(self.provenance, Provenance):
            raise TypeError("provenance must be a Provenance value.")
        if self.value is not None and not isinstance(
            self.value, (str, int, float, bool)
        ):
            raise TypeError("Telemetry values must be JSON-compatible scalars.")
        if isinstance(self.value, float) and not math.isfinite(self.value):
            raise ValueError("Telemetry values must be finite.")
        time_ns = seconds_to_nanoseconds(self.generated_time_s, name="generated_time_s")
        object.__setattr__(self, "generated_time_ns", time_ns)
        object.__setattr__(self, "generated_time_s", nanoseconds_to_seconds(time_ns))

    def to_dict(self) -> dict[str, object]:
        return {
            "measurement_id": self.measurement_id,
            "name": self.name,
            "value": self.value,
            "unit": self.unit,
            "generated_time_s": self.generated_time_s,
            "origin": self.origin,
            "provenance": self.provenance.value,
            "model_version": self.model_version,
        }


@dataclass(frozen=True)
class TelemetryPacket:
    packet_id: str
    source: str
    generated_time_s: float
    measurements: tuple[TelemetryMeasurement, ...]
    model_version: str = MODEL_VERSION
    provenance: Provenance = Provenance.SIMULATED
    generated_time_ns: int = field(init=False)

    def __post_init__(self) -> None:
        if not isinstance(self.packet_id, str) or not self.packet_id.strip():
            raise ValueError("packet_id must be a non-empty string.")
        if not isinstance(self.source, str) or not self.source.strip():
            raise ValueError("source must be a non-empty string.")
        if not isinstance(self.model_version, str) or not self.model_version.strip():
            raise ValueError("model_version must be a non-empty string.")
        if not isinstance(self.provenance, Provenance):
            raise TypeError("provenance must be a Provenance value.")
        if not isinstance(self.measurements, tuple) or any(
            not isinstance(item, TelemetryMeasurement) for item in self.measurements
        ):
            raise TypeError("measurements must be a tuple of measurements.")
        time_ns = seconds_to_nanoseconds(self.generated_time_s, name="generated_time_s")
        object.__setattr__(self, "generated_time_ns", time_ns)
        object.__setattr__(self, "generated_time_s", nanoseconds_to_seconds(time_ns))
        if any(
            measurement.generated_time_ns != time_ns
            for measurement in self.measurements
        ):
            raise ValueError("Packet and measurement generation times must match.")
        if any(
            measurement.provenance is not self.provenance
            for measurement in self.measurements
        ):
            raise ValueError("Packet and measurement provenance must match.")

    def to_dict(self) -> dict[str, object]:
        return {
            "packet_id": self.packet_id,
            "source": self.source,
            "generated_time_s": self.generated_time_s,
            "provenance": self.provenance.value,
            "model_version": self.model_version,
            "measurements": [item.to_dict() for item in self.measurements],
        }
