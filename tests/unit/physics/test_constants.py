from patch_beyond.physics.constants import (
    METERS_PER_KILOMETER,
    SPEED_OF_LIGHT_M_S,
)


def test_speed_of_light() -> None:
    assert SPEED_OF_LIGHT_M_S == 299_792_458


def test_meters_per_kilometer() -> None:
    assert METERS_PER_KILOMETER == 1_000
