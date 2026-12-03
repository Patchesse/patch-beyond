from patch_beyond.commands.command import Command
from patch_beyond.commands.processor import CommandProcessor
from patch_beyond.spacecraft.state import OperationalStatus, SpacecraftState
from patch_beyond.telemetry.generator import TelemetryGenerator


def make_processor() -> tuple[SpacecraftState, CommandProcessor]:
    spacecraft = SpacecraftState()
    return spacecraft, CommandProcessor(spacecraft, TelemetryGenerator())


def test_get_state_command_returns_virtual_state() -> None:
    spacecraft, processor = make_processor()
    result = processor.process(Command("C1", "get_state", {}, 0.0), 0.0)
    assert result.accepted
    assert result.data["operational_status"] == "nominal"
    assert spacecraft.status is OperationalStatus.NOMINAL


def test_request_telemetry_returns_simulated_packet() -> None:
    _, processor = make_processor()
    result = processor.process(Command("C2", "request_telemetry", {}, 0.0), 1.5)
    assert result.accepted
    packet = result.data["telemetry"]
    assert isinstance(packet, dict)
    assert packet["generated_time_s"] == 1.5
    assert packet["provenance"] == "Simulated"


def test_transition_command_changes_state_only_after_validation() -> None:
    spacecraft, processor = make_processor()
    invalid = processor.process(
        Command("C3", "transition_state", {"target_state": "unknown"}, 0.0),
        0.0,
    )
    assert not invalid.accepted
    assert spacecraft.status is OperationalStatus.NOMINAL
    valid = processor.process(
        Command("C4", "transition_state", {"target_state": "degraded"}, 0.0),
        0.0,
    )
    assert valid.accepted
    assert spacecraft.status is OperationalStatus.DEGRADED


def test_unknown_command_and_extra_parameters_are_rejected() -> None:
    spacecraft, processor = make_processor()
    unknown = processor.process(Command("C5", "shell", {}, 0.0), 0.0)
    invalid = processor.process(Command("C6", "get_state", {"extra": True}, 0.0), 0.0)
    assert not unknown.accepted
    assert not invalid.accepted
    assert spacecraft.status is OperationalStatus.NOMINAL


def test_command_parameters_are_copied_and_serializable() -> None:
    parameters = {"target_state": "degraded"}
    command = Command("C7", "transition_state", parameters, 0.5)
    parameters["target_state"] = "failed"
    assert command.to_dict()["parameters"] == {"target_state": "degraded"}
