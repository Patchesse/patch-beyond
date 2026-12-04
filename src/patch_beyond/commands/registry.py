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
    description: str = ""
    syntax: str = ""
    required_parameters: tuple[dict[str, object], ...] = ()
    optional_parameters: tuple[dict[str, object], ...] = ()
    valid_example: str = ""
    expected_response: str = ""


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
        *,
        description: str = "",
        syntax: str = "",
        required_parameters: tuple[dict[str, object], ...] = (),
        optional_parameters: tuple[dict[str, object], ...] = (),
        valid_example: str = "",
        expected_response: str = "",
    ) -> None:
        if not isinstance(command_type, str) or not command_type.strip():
            raise ValueError("command_type must be a non-empty string.")
        if command_type in self._definitions:
            raise ValueError(f"Command type already registered: {command_type}")
        self._definitions[command_type] = CommandDefinition(
            validator=validator,
            action=action,
            description=description,
            syntax=syntax,
            required_parameters=required_parameters,
            optional_parameters=optional_parameters,
            valid_example=valid_example,
            expected_response=expected_response,
        )

    def get(self, command_type: str) -> CommandDefinition:
        try:
            return self._definitions[command_type]
        except KeyError as exc:
            raise UnknownCommandError(f"Unknown command type: {command_type}") from exc

    @property
    def command_types(self) -> tuple[str, ...]:
        return tuple(self._definitions)

    @property
    def command_catalog(self) -> tuple[dict[str, object], ...]:
        """Return help metadata registered alongside each executable command."""
        return tuple(
            {
                "command_type": command_type,
                "description": definition.description,
                "syntax": definition.syntax,
                "required_parameters": list(definition.required_parameters),
                "optional_parameters": list(definition.optional_parameters),
                "valid_example": definition.valid_example,
                "expected_response": definition.expected_response,
            }
            for command_type, definition in self._definitions.items()
        )
