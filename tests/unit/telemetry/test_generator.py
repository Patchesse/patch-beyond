import json

from patch_beyond.spacecraft.state import OperationalStatus
from patch_beyond.telemetry.generator import TelemetryGenerator
from patch_beyond.telemetry.packet import Provenance


def test_generated_measurement_is_labeled_simulated_and_versioned() -> None:
    packet = TelemetryGenerator().generate(OperationalStatus.NOMINAL, 2.0)
    data = packet.to_dict()
    assert data["provenance"] == Provenance.SIMULATED.value
    assert data["model_version"]
    assert data["measurements"][0]["value"] == "nominal"
    assert data["measurements"][0]["generated_time_s"] == 2.0
    json.dumps(data, allow_nan=False)


def test_packet_ids_are_deterministic() -> None:
    generator = TelemetryGenerator()
    first = generator.generate(OperationalStatus.NOMINAL, 0.0)
    second = generator.generate(OperationalStatus.NOMINAL, 0.0)
    assert first.packet_id == "telemetry-000001"
    assert second.packet_id == "telemetry-000002"
