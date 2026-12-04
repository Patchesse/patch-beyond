import pytest

from patch_beyond.simulation.event_queue import EventQueue


def test_empty_queue_peek_and_pop_return_none() -> None:
    queue = EventQueue()
    assert queue.peek() is None
    assert queue.pop() is None
    assert queue.is_empty


def test_queue_orders_by_time_then_priority_then_sequence() -> None:
    queue = EventQueue()
    later = queue.schedule("later", 2.0)
    low_priority = queue.schedule("low", 1.0, priority=5)
    first = queue.schedule("first", 1.0, priority=0)
    second = queue.schedule("second", 1.0, priority=0)
    assert [queue.pop(), queue.pop(), queue.pop(), queue.pop()] == [
        first,
        second,
        low_priority,
        later,
    ]


def test_queue_peek_does_not_remove_event() -> None:
    queue = EventQueue()
    event = queue.schedule("event", 1.0)
    assert queue.peek() == event
    assert len(queue) == 1
    assert queue.pop() == event


@pytest.mark.parametrize(
    "event_type, scheduled_time_s",
    [
        ("", 1.0),
        ("valid", -1.0),
        ("valid", float("nan")),
        ("valid", float("inf")),
    ],
)
def test_queue_rejects_invalid_events(event_type: str, scheduled_time_s: float) -> None:
    queue = EventQueue()
    with pytest.raises(ValueError):
        queue.schedule(event_type, scheduled_time_s)


def test_queue_rejects_duplicate_event_ids() -> None:
    queue = EventQueue()
    queue.schedule("event", 0.0, event_id="fixed")
    with pytest.raises(ValueError, match="Duplicate"):
        queue.schedule("event", 1.0, event_id="fixed")


def test_payload_is_copied_at_scheduling_time() -> None:
    queue = EventQueue()
    payload = {"value": 1}
    event = queue.schedule("event", 0.0, payload)
    payload["value"] = 2
    assert event.payload["value"] == 1
