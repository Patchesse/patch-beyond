"""Explicit allow-list of supported virtual command types."""

from collections.abc import Callable, Mapping
from dataclasses import dataclass

from patch_beyond.spacecraft.state import SpacecraftState
from patch_beyond.telemetry.generator import TelemetryGenerator

ParameterValidator = Callable[[Mapping[str, object]], Mapping[str, object]]


@dataclass(frozen=True)
class CommandContext:
    spacecraft: SpacecraftState
    telemetry_generator: TelemetryGenerator
    simulated_time_s: float


CommandAction = Callable[[Mapping[str, object], CommandContext], Mapping[str, object]]


@dataclass(frozen=True)
class CommandDefinition:
    validator: ParameterValidator
    action: CommandAction


class UnknownCommandError(ValueError):
    """Raised when a command type is not in the explicit registry."""


class CommandRegistry:
    def __init__(self) -> None:
        self._definitions: dict[str, CommandDefinition] = {}

    def register(
        self,
        command_type: str,
        validator: ParameterValidator,
        action: CommandAction,
    ) -> None:
        if not isinstance(command_type, str) or not command_type.strip():
            raise ValueError("command_type must be a non-empty string.")
        if command_type in self._definitions:
            raise ValueError(f"Command type already registered: {command_type}")
        self._definitions[command_type] = CommandDefinition(validator, action)

    def get(self, command_type: str) -> CommandDefinition:
        try:
            return self._definitions[command_type]
        except KeyError as exc:
            raise UnknownCommandError(f"Unknown command type: {command_type}") from exc

    @property
    def command_types(self) -> tuple[str, ...]:
        return tuple(self._definitions)
