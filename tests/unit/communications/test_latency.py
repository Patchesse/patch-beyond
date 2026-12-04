import math

import pytest

from patch_beyond.communications.latency import (
    one_way_light_time_s,
    round_trip_time_s,
)
from patch_beyond.physics.constants import SPEED_OF_LIGHT_M_S


def test_v01_one_way_light_time_at_reference_distance() -> None:
    distance_m = 299_792.458 * 1_000
    assert one_way_light_time_s(distance_m) == pytest.approx(1.0, abs=0.001)


def test_round_trip_includes_processing_duration() -> None:
    assert round_trip_time_s(SPEED_OF_LIGHT_M_S, 0.25) == pytest.approx(2.25)


@pytest.mark.parametrize("distance_m", [-1.0, float("nan"), float("inf")])
def test_one_way_rejects_invalid_distance(distance_m: float) -> None:
    with pytest.raises(ValueError):
        one_way_light_time_s(distance_m)


@pytest.mark.parametrize("processing_s", [-1.0, float("nan"), float("inf")])
def test_round_trip_rejects_invalid_processing_duration(
    processing_s: float,
) -> None:
    with pytest.raises(ValueError):
        round_trip_time_s(0.0, processing_s)


def test_zero_distance_has_zero_propagation_time() -> None:
    assert one_way_light_time_s(0.0) == 0.0
    assert round_trip_time_s(0.0, 0.5) == 0.5


def test_calculated_light_time_is_finite() -> None:
    assert math.isfinite(one_way_light_time_s(1e308))
