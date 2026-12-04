"""Conversions for finite, non-negative distances."""

import math

from patch_beyond.physics.constants import METERS_PER_KILOMETER


def _validate_distance(value: float) -> None:
    """Reject distances outside the supported physical domain."""
    if not math.isfinite(value) or value < 0:
        raise ValueError("Distance must be finite and non-negative.")


def kilometers_to_meters(distance_km: float) -> float:
    """Convert a distance in kilometers to meters."""
    _validate_distance(distance_km)

    distance_m = distance_km * float(METERS_PER_KILOMETER)

    if not math.isfinite(distance_m):
        raise OverflowError("Converted distance exceeds float range.")

    return distance_m


def meters_to_kilometers(distance_m: float) -> float:
    """Convert a distance in meters to kilometers."""
    _validate_distance(distance_m)

    return distance_m / METERS_PER_KILOMETER
