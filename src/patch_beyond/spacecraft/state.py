"""Generic educational operational state for a simulated spacecraft."""

from enum import StrEnum


class OperationalStatus(StrEnum):
    NOMINAL = "nominal"
    DEGRADED = "degraded"
    SAFE_MODE = "safe_mode"
    FAILED = "failed"


_ALLOWED_TRANSITIONS: dict[OperationalStatus, frozenset[OperationalStatus]] = {
    OperationalStatus.NOMINAL: frozenset(
        {
            OperationalStatus.DEGRADED,
            OperationalStatus.SAFE_MODE,
            OperationalStatus.FAILED,
        }
    ),
    OperationalStatus.DEGRADED: frozenset(
        {
            OperationalStatus.NOMINAL,
            OperationalStatus.SAFE_MODE,
            OperationalStatus.FAILED,
        }
    ),
    OperationalStatus.SAFE_MODE: frozenset(
        {
            OperationalStatus.NOMINAL,
            OperationalStatus.DEGRADED,
            OperationalStatus.FAILED,
        }
    ),
    OperationalStatus.FAILED: frozenset(),
}


class SpacecraftState:
    """Mutable state whose only changes pass through validated transitions."""

    def __init__(
        self,
        initial_status: OperationalStatus = OperationalStatus.NOMINAL,
        *,
        spacecraft_id: str = "SIM-SPACECRAFT-001",
    ) -> None:
        if not isinstance(initial_status, OperationalStatus):
            raise TypeError("initial_status must be an OperationalStatus.")
        if not isinstance(spacecraft_id, str) or not spacecraft_id.strip():
            raise ValueError("spacecraft_id must be a non-empty string.")
        self._status = initial_status
        self._spacecraft_id = spacecraft_id

    @property
    def status(self) -> OperationalStatus:
        return self._status

    @property
    def spacecraft_id(self) -> str:
        return self._spacecraft_id

    def can_transition_to(self, target: OperationalStatus) -> bool:
        return target in _ALLOWED_TRANSITIONS[self._status]

    def transition_to(self, target: OperationalStatus) -> None:
        if not isinstance(target, OperationalStatus):
            raise TypeError("target must be an OperationalStatus.")
        if not self.can_transition_to(target):
            raise ValueError(
                f"Transition from {self._status.value} to {target.value} "
                "is not allowed."
            )
        self._status = target

    def snapshot(self) -> dict[str, str]:
        return {
            "spacecraft_id": self._spacecraft_id,
            "operational_status": self._status.value,
        }
