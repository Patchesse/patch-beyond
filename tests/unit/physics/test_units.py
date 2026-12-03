import pytest

from patch_beyond.physics.units import (
    kilometers_to_meters,
    meters_to_kilometers,
)


@pytest.mark.parametrize(
    ("distance_km", "expected_m"),
    [(0.0, 0.0), (1.0, 1_000.0), (299_792.458, 299_792_458.0)],
)
def test_kilometers_to_meters(distance_km: float, expected_m: float) -> None:
    assert kilometers_to_meters(distance_km) == pytest.approx(expected_m)


@pytest.mark.parametrize(
    ("distance_m", "expected_km"),
    [(0.0, 0.0), (1_000.0, 1.0), (299_792_458.0, 299_792.458)],
)
def test_meters_to_kilometers(distance_m: float, expected_km: float) -> None:
    assert meters_to_kilometers(distance_m) == pytest.approx(expected_km)


@pytest.mark.parametrize(
    "invalid_distance", [-1.0, float("nan"), float("inf"), float("-inf")]
)
def test_invalid_distances(invalid_distance: float) -> None:
    with pytest.raises(ValueError):
        kilometers_to_meters(invalid_distance)
    with pytest.raises(ValueError):
        meters_to_kilometers(invalid_distance)


def test_round_trip_conversion() -> None:
    original_km = 123.456
    assert meters_to_kilometers(kilometers_to_meters(original_km)) == (
        pytest.approx(original_km)
    )


def test_conversion_overflow() -> None:
    with pytest.raises(OverflowError):
        kilometers_to_meters(1e308)
