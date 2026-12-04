"""Deterministic telemetry generation for the generic spacecraft model."""

from patch_beyond import MODEL_VERSION
from patch_beyond.spacecraft.state import OperationalStatus
from patch_beyond.telemetry.packet import (
    Provenance,
    TelemetryMeasurement,
    TelemetryPacket,
)


class TelemetryGenerator:
    """Generate model-labelled values without claiming historical spacecraft data."""

    def __init__(self) -> None:
        self._packet_sequence = 0

    def generate(
        self,
        status: OperationalStatus,
        generated_time_s: float,
        *,
        source: str = "SIM-SPACECRAFT-001",
    ) -> TelemetryPacket:
        if not isinstance(status, OperationalStatus):
            raise TypeError("status must be an OperationalStatus.")
        next_sequence = self._packet_sequence + 1
        packet_id = f"telemetry-{next_sequence:06d}"
        measurement = TelemetryMeasurement(
            measurement_id=f"{packet_id}-001",
            name="spacecraft.operational_status",
            value=status.value,
            unit="1",
            generated_time_s=generated_time_s,
            origin="PATCH Beyond generic virtual spacecraft model",
            provenance=Provenance.SIMULATED,
            model_version=MODEL_VERSION,
        )
        packet = TelemetryPacket(
            packet_id=packet_id,
            source=source,
            generated_time_s=generated_time_s,
            measurements=(measurement,),
        )
        self._packet_sequence = next_sequence
        return packet
