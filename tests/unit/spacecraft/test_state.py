import pytest

from patch_beyond.spacecraft.state import OperationalStatus, SpacecraftState


def test_spacecraft_transitions_through_controlled_operations() -> None:
    spacecraft = SpacecraftState()
    spacecraft.transition_to(OperationalStatus.DEGRADED)
    assert spacecraft.status is OperationalStatus.DEGRADED
    spacecraft.transition_to(OperationalStatus.NOMINAL)
    assert spacecraft.snapshot()["operational_status"] == "nominal"


def test_failed_state_is_terminal() -> None:
    spacecraft = SpacecraftState(OperationalStatus.FAILED)
    assert not spacecraft.can_transition_to(OperationalStatus.NOMINAL)
    with pytest.raises(ValueError):
        spacecraft.transition_to(OperationalStatus.NOMINAL)


def test_invalid_transition_does_not_change_state() -> None:
    spacecraft = SpacecraftState()
    with pytest.raises(ValueError):
        spacecraft.transition_to(OperationalStatus.NOMINAL)
    assert spacecraft.status is OperationalStatus.NOMINAL
