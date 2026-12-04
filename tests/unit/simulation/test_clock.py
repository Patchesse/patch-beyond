import pytest

from patch_beyond.simulation.clock import VirtualClock


def test_clock_advances_by_simulated_duration() -> None:
    clock = VirtualClock()
    assert clock.advance_by(1.25) == 1.25
    assert clock.now_ns == 1_250_000_000


def test_pause_blocks_ordinary_advance_and_resume_restores_it() -> None:
    clock = VirtualClock()
    clock.pause()
    assert clock.advance_by(2.0) == 0.0
    clock.resume()
    assert clock.advance_by(2.0) == 2.0


def test_pause_still_validates_advance_input() -> None:
    clock = VirtualClock()
    clock.pause()
    with pytest.raises(ValueError):
        clock.advance_by(-1.0)


def test_real_time_is_scaled_without_reading_or_waiting_on_system_clock() -> None:
    clock = VirtualClock(acceleration_factor=3.0)
    assert clock.advance_real_time(2.0) == 6.0
    assert clock.real_time_elapsed_s == 2.0
    assert clock.now_s == 6.0


def test_paused_clock_tracks_real_duration_but_does_not_advance_simulation() -> None:
    clock = VirtualClock(acceleration_factor=4.0)
    clock.pause()
    assert clock.advance_real_time(3.0) == 0.0
    assert clock.real_time_elapsed_s == 3.0


@pytest.mark.parametrize("invalid", [-1.0, 0.0, float("nan"), float("inf")])
def test_acceleration_factor_must_be_positive_and_finite(invalid: float) -> None:
    with pytest.raises(ValueError):
        VirtualClock(acceleration_factor=invalid)


@pytest.mark.parametrize("invalid", [-1.0, float("nan"), float("inf")])
def test_clock_rejects_invalid_durations(invalid: float) -> None:
    clock = VirtualClock()
    with pytest.raises(ValueError):
        clock.advance_by(invalid)
    with pytest.raises(ValueError):
        clock.advance_real_time(invalid)


def test_sub_nanosecond_durations_use_half_even_rounding() -> None:
    clock = VirtualClock()
    clock.advance_by(0.5e-9)
    assert clock.now_ns == 0
    clock.advance_by(1.5e-9)
    assert clock.now_ns == 2


def test_clock_rejects_time_overflow_without_partial_advance() -> None:
    clock = VirtualClock(1e308)
    original = clock.now_ns
    with pytest.raises(OverflowError):
        clock.advance_by(1e308)
    assert clock.now_ns == original
