"""Deterministic virtual time represented as integer nanoseconds."""

import math
from decimal import ROUND_CEILING, ROUND_HALF_EVEN, Decimal

_NANOSECONDS_PER_SECOND = 1_000_000_000
_NANOSECONDS_PER_SECOND_DECIMAL = Decimal(_NANOSECONDS_PER_SECOND)


def _seconds_decimal(seconds: float, name: str) -> Decimal:
    if isinstance(seconds, bool) or not isinstance(seconds, (int, float)):
        raise TypeError(f"{name} must be a real number.")
    try:
        seconds_float = float(seconds)
    except OverflowError as exc:
        raise OverflowError(f"{name} is outside the supported range.") from exc
    if not math.isfinite(seconds_float) or seconds_float < 0:
        raise ValueError(f"{name} must be finite and non-negative.")
    return Decimal(str(seconds))


def seconds_to_nanoseconds(seconds: float, *, name: str = "duration") -> int:
    """Quantize finite non-negative seconds to the nearest nanosecond.

    Ties use round-half-to-even. Positive durations below half a nanosecond
    therefore quantize to zero.
    """
    nanoseconds = (
        _seconds_decimal(seconds, name) * _NANOSECONDS_PER_SECOND_DECIMAL
    ).to_integral_value(rounding=ROUND_HALF_EVEN)
    return int(nanoseconds)


def seconds_to_nanoseconds_ceil(seconds: float, *, name: str = "duration") -> int:
    """Round a non-negative duration upward to the next whole nanosecond.

    Use for event delays that must not complete before the supplied duration.
    """
    nanoseconds = (
        _seconds_decimal(seconds, name) * _NANOSECONDS_PER_SECOND_DECIMAL
    ).to_integral_value(rounding=ROUND_CEILING)
    return int(nanoseconds)


def real_time_advance_nanoseconds(
    real_duration_s: float, acceleration_factor: float
) -> tuple[int, int]:
    """Convert supplied real time to real and scaled virtual nanoseconds."""
    real_seconds = _seconds_decimal(real_duration_s, "real_duration_s")
    if isinstance(acceleration_factor, bool) or not isinstance(
        acceleration_factor, (int, float)
    ):
        raise TypeError("acceleration_factor must be a real number.")
    if not math.isfinite(acceleration_factor) or acceleration_factor <= 0:
        raise ValueError("acceleration_factor must be finite and positive.")
    factor = Decimal(str(acceleration_factor))
    real_ns = int(
        (real_seconds * _NANOSECONDS_PER_SECOND_DECIMAL).to_integral_value(
            rounding=ROUND_HALF_EVEN
        )
    )
    scaled_ns = int(
        (real_seconds * factor * _NANOSECONDS_PER_SECOND_DECIMAL).to_integral_value(
            rounding=ROUND_HALF_EVEN
        )
    )
    return real_ns, scaled_ns


def nanoseconds_to_seconds(nanoseconds: int) -> float:
    """Convert an integer nanosecond time to finite floating-point seconds."""
    if isinstance(nanoseconds, bool) or not isinstance(nanoseconds, int):
        raise TypeError("nanoseconds must be an integer.")
    try:
        seconds = float(Decimal(nanoseconds) / _NANOSECONDS_PER_SECOND_DECIMAL)
    except (OverflowError, ValueError) as exc:
        raise OverflowError("Time exceeds the supported floating-point range.") from exc
    if not math.isfinite(seconds):
        raise OverflowError("Time exceeds the supported floating-point range.")
    return seconds


class VirtualClock:
    """A manually advanced clock that never consults the operating-system clock."""

    def __init__(
        self, start_time_s: float = 0.0, acceleration_factor: float = 1.0
    ) -> None:
        self._now_ns = seconds_to_nanoseconds(start_time_s, name="start_time_s")
        self._real_elapsed_ns = 0
        self._paused = False
        self._acceleration_factor = 1.0
        self.set_acceleration_factor(acceleration_factor)
        nanoseconds_to_seconds(self._now_ns)

    @property
    def now_ns(self) -> int:
        return self._now_ns

    @property
    def now_s(self) -> float:
        return nanoseconds_to_seconds(self._now_ns)

    @property
    def real_time_elapsed_s(self) -> float:
        """Accumulated real duration explicitly supplied to advance_real_time."""
        return nanoseconds_to_seconds(self._real_elapsed_ns)

    @property
    def is_paused(self) -> bool:
        return self._paused

    @property
    def acceleration_factor(self) -> float:
        return self._acceleration_factor

    def set_acceleration_factor(self, factor: float) -> None:
        if isinstance(factor, bool) or not isinstance(factor, (int, float)):
            raise TypeError("acceleration_factor must be a real number.")
        if not math.isfinite(factor) or factor <= 0:
            raise ValueError("acceleration_factor must be finite and positive.")
        self._acceleration_factor = float(factor)

    def pause(self) -> None:
        self._paused = True

    def resume(self) -> None:
        self._paused = False

    def advance_by(self, duration_s: float) -> float:
        """Advance by simulated seconds; an ordinary advance is ignored paused."""
        duration_ns = seconds_to_nanoseconds(duration_s)
        if self._paused:
            return self.now_s
        return self._advance_by_ns(duration_ns)

    def advance_real_time(self, real_duration_s: float) -> float:
        """Account for supplied real time and scale it into virtual time.

        This method does not wait or read a system clock. While paused, real
        elapsed time is recorded but no simulated time is added.
        """
        real_ns, scaled_ns = real_time_advance_nanoseconds(
            real_duration_s, self._acceleration_factor
        )
        if not self._paused:
            self._validate_next_time(self._now_ns + scaled_ns)
        self._record_real_elapsed_ns(real_ns)
        if not self._paused:
            self._now_ns += scaled_ns
        return self.now_s

    def _record_real_elapsed_ns(self, real_duration_ns: int) -> None:
        next_real_ns = self._real_elapsed_ns + real_duration_ns
        nanoseconds_to_seconds(next_real_ns)
        self._real_elapsed_ns = next_real_ns

    def _advance_by_ns(self, duration_ns: int) -> float:
        next_time_ns = self._now_ns + duration_ns
        self._validate_next_time(next_time_ns)
        self._now_ns = next_time_ns
        return self.now_s

    def _advance_to_ns(self, target_ns: int, *, while_paused: bool = False) -> float:
        if target_ns < self._now_ns:
            raise ValueError("Virtual time cannot move backwards.")
        if self._paused and not while_paused:
            return self.now_s
        self._validate_next_time(target_ns)
        self._now_ns = target_ns
        return self.now_s

    @staticmethod
    def _validate_next_time(time_ns: int) -> None:
        nanoseconds_to_seconds(time_ns)
