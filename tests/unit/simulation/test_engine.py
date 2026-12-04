import pytest

from patch_beyond.simulation.clock import VirtualClock
from patch_beyond.simulation.engine import (
    EventLoopLimitError,
    SimulationEngine,
)
from patch_beyond.simulation.event import Event


def test_engine_processes_events_in_order_and_advances_to_target() -> None:
    engine = SimulationEngine()
    observed: list[str] = []
    engine.register_handler(
        "record", lambda event, _engine: observed.append(event.event_id)
    )
    engine.schedule_event("record", 2.0, event_id="later")
    engine.schedule_event("record", 1.0, event_id="first")
    records = engine.run_until(3.0)
    assert observed == ["first", "later"]
    assert [record.status for record in records] == ["processed", "processed"]
    assert engine.clock.now_s == 3.0
    assert not engine.pending_events


def test_engine_rejects_events_and_targets_in_the_past() -> None:
    engine = SimulationEngine()
    engine.run_until(2.0)
    with pytest.raises(ValueError, match="past"):
        engine.schedule_event("event", 1.0)
    with pytest.raises(ValueError, match="before"):
        engine.run_until(1.0)


def test_handler_errors_are_recorded_and_later_events_continue() -> None:
    engine = SimulationEngine()
    engine.register_handler("bad", lambda _event, _engine: _raise())
    engine.register_handler("good", lambda _event, _engine: "ok")
    engine.schedule_event("bad", 1.0)
    engine.schedule_event("good", 2.0)
    records = engine.run()
    assert [record.status for record in records] == ["failed", "processed"]
    assert records[0].error == "ValueError: deliberate handler failure"


def _raise() -> None:
    raise ValueError("deliberate handler failure")


def test_handler_can_schedule_an_event_at_the_same_instant() -> None:
    engine = SimulationEngine()
    seen: list[str] = []

    def handler(event: Event, current_engine: SimulationEngine) -> None:
        event_id = event.event_id
        seen.append(event_id)
        if event_id == "initial":
            current_engine.schedule_event("record", current_engine.clock.now_s)

    engine.register_handler("record", handler)
    engine.schedule_event("record", 1.0, event_id="initial")
    engine.run()
    assert seen == ["initial", "event-000002"]


def test_same_time_event_loop_is_limited_and_pending_event_is_preserved() -> None:
    engine = SimulationEngine(max_events_per_timestamp=2)

    def repeat(_event: Event, current_engine: SimulationEngine) -> None:
        current_engine.schedule_event("repeat", current_engine.clock.now_s)

    engine.register_handler("repeat", repeat)
    engine.schedule_event("repeat", 0.0)
    engine.process_next_event()
    engine.process_next_event()
    with pytest.raises(EventLoopLimitError):
        engine.process_next_event()
    assert len(engine.pending_events) == 1


def test_paused_run_stops_but_explicit_single_step_processes_one_event() -> None:
    clock = VirtualClock()
    engine = SimulationEngine(clock)
    engine.register_handler("event", lambda _event, _engine: None)
    engine.schedule_event("event", 5.0)
    clock.pause()
    assert engine.run_until(10.0) == ()
    assert clock.now_s == 0.0
    record = engine.process_next_event()
    assert record is not None
    assert clock.now_s == 5.0
    assert clock.is_paused


def test_run_while_paused_preserves_all_events() -> None:
    clock = VirtualClock()
    engine = SimulationEngine(clock)
    engine.schedule_event("unhandled", 2.0)
    clock.pause()
    assert engine.run() == ()
    assert len(engine.pending_events) == 1


def test_handler_pause_stops_run_until_after_current_event() -> None:
    clock = VirtualClock()
    engine = SimulationEngine(clock)

    def pause_on_event(_event: Event, current_engine: SimulationEngine) -> None:
        current_engine.clock.pause()

    engine.register_handler("pause", pause_on_event)
    engine.schedule_event("pause", 1.0)
    engine.schedule_event("later", 2.0)
    records = engine.run_until(5.0)
    assert len(records) == 1
    assert clock.now_s == 1.0
    assert len(engine.pending_events) == 1


def test_unhandled_event_is_recorded_as_a_failure() -> None:
    engine = SimulationEngine()
    engine.schedule_event("unhandled", 0.0)
    record = engine.process_next_event()
    assert record is not None
    assert record.status == "failed"
    assert record.error == "KeyError: 'unhandled'"


def test_real_time_advance_applies_scale_and_processes_events_at_scheduled_time() -> (
    None
):
    clock = VirtualClock(acceleration_factor=10.0)
    engine = SimulationEngine(clock)
    seen: list[float] = []
    engine.register_handler(
        "tick", lambda _event, current: seen.append(current.clock.now_s)
    )
    engine.schedule_event("tick", 1.0)

    records = engine.advance_real_time(0.15)

    assert [record.processed_time_s for record in records] == [1.0]
    assert seen == [1.0]
    assert clock.now_s == 1.5
    assert clock.real_time_elapsed_s == 0.15


def test_paused_real_time_advance_does_not_change_virtual_time_or_process_events() -> (
    None
):
    clock = VirtualClock()
    clock.pause()
    engine = SimulationEngine(clock)
    engine.schedule_event("tick", 1.0)

    assert engine.advance_real_time(2.0) == ()
    assert clock.now_s == 0.0
    assert clock.real_time_elapsed_s == 2.0
    assert len(engine.pending_events) == 1
