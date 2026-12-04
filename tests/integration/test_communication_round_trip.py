from patch_beyond.commands.command import Command
from patch_beyond.commands.processor import CommandProcessor
from patch_beyond.communications.link import CommunicationLink
from patch_beyond.simulation.engine import SimulationEngine
from patch_beyond.spacecraft.state import OperationalStatus, SpacecraftState
from patch_beyond.telemetry.generator import TelemetryGenerator


def test_command_effect_and_response_follow_outbound_processing_inbound_time() -> None:
    engine = SimulationEngine()
    spacecraft = SpacecraftState()
    processor = CommandProcessor(spacecraft, TelemetryGenerator())
    link = CommunicationLink(
        engine,
        spacecraft,
        processor,
        distance_m=299_792_458.0,
        processing_duration_s=0.25,
    )
    command = Command("CMD-1", "transition_state", {"target_state": "degraded"}, 0.0)
    link.send_command(command)
    assert spacecraft.status is OperationalStatus.NOMINAL

    first = engine.process_next_event()
    assert first is not None
    assert first.event_type == "communication.command_arrival"
    assert engine.clock.now_s == 1.0
    assert spacecraft.status is OperationalStatus.NOMINAL
    assert not link.outcomes

    second = engine.process_next_event()
    assert second is not None
    assert second.event_type == "communication.processing_complete"
    assert engine.clock.now_s == 1.25
    assert spacecraft.status is OperationalStatus.DEGRADED
    assert not link.outcomes

    third = engine.process_next_event()
    assert third is not None
    assert third.event_type == "communication.response_arrival"
    assert engine.clock.now_s == 2.25
    assert link.outcomes[0].received_time_s >= 2.0 + 0.25
    assert link.outcomes[0].command_result.accepted


def test_zero_distance_still_processes_as_ordered_discrete_events() -> None:
    engine = SimulationEngine()
    spacecraft = SpacecraftState()
    processor = CommandProcessor(spacecraft, TelemetryGenerator())
    link = CommunicationLink(engine, spacecraft, processor, 0.0, 0.0)
    link.send_command(Command("CMD-2", "get_state", {}, 0.0))
    records = engine.run()
    assert [record.event_type for record in records] == [
        "communication.command_arrival",
        "communication.processing_complete",
        "communication.response_arrival",
    ]
    assert link.outcomes[0].received_time_s == 0.0


def test_sub_nanosecond_delays_are_rounded_up_not_delivered_early() -> None:
    engine = SimulationEngine()
    spacecraft = SpacecraftState()
    processor = CommandProcessor(spacecraft, TelemetryGenerator())
    distance_m = 0.12
    processing_duration_s = 0.4e-9
    link = CommunicationLink(
        engine,
        spacecraft,
        processor,
        distance_m,
        processing_duration_s,
    )
    link.send_command(Command("CMD-3", "get_state", {}, 0.0))
    engine.run()
    outcome = link.outcomes[0]
    minimum_duration_s = 2 * link.one_way_latency_s + processing_duration_s
    assert outcome.received_time_s >= minimum_duration_s


def test_multiple_commands_at_same_time_keep_distinct_response_ids() -> None:
    engine = SimulationEngine()
    spacecraft = SpacecraftState()
    processor = CommandProcessor(spacecraft, TelemetryGenerator())
    link = CommunicationLink(engine, spacecraft, processor, 0.0, 0.0)
    link.send_command(Command("CMD-A", "get_state", {}, 0.0))
    link.send_command(Command("CMD-B", "request_telemetry", {}, 0.0))
    engine.run()
    assert [outcome.command_id for outcome in link.outcomes] == ["CMD-A", "CMD-B"]
    assert len({outcome.response_message_id for outcome in link.outcomes}) == 2
    assert all(outcome.command_result.accepted for outcome in link.outcomes)
