"""Ideal electromagnetic signal travel-time calculations."""

import math

from patch_beyond.physics.constants import SPEED_OF_LIGHT_M_S


def _validate_nonnegative_finite(value: float, name: str) -> None:
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        raise TypeError(f"{name} must be a real number.")
    try:
        is_finite = math.isfinite(value)
    except OverflowError:
        is_finite = False
    if not is_finite or value < 0:
        raise ValueError(f"{name} must be finite and non-negative.")


def one_way_light_time_s(distance_m: float) -> float:
    """Return ideal one-way light time for a fixed SI distance in vacuum."""
    _validate_nonnegative_finite(distance_m, "distance_m")
    duration_s = distance_m / SPEED_OF_LIGHT_M_S
    if not math.isfinite(duration_s):
        raise OverflowError("Calculated light time exceeds the supported range.")
    return duration_s


def round_trip_time_s(distance_m: float, processing_s: float = 0.0) -> float:
    """Return round-trip propagation time plus spacecraft processing time."""
    _validate_nonnegative_finite(distance_m, "distance_m")
    _validate_nonnegative_finite(processing_s, "processing_s")
    one_way_s = one_way_light_time_s(distance_m)
    duration_s = 2.0 * one_way_s + processing_s
    if not math.isfinite(duration_s):
        raise OverflowError("Calculated round-trip time exceeds the supported range.")
    return duration_s
