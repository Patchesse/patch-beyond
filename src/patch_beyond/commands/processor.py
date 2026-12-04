"""Validate and execute allow-listed virtual spacecraft commands."""

from collections.abc import Mapping

from patch_beyond.commands.command import Command, CommandResult
from patch_beyond.commands.registry import (
    CommandContext,
    CommandRegistry,
    UnknownCommandError,
)
from patch_beyond.spacecraft.state import OperationalStatus, SpacecraftState
from patch_beyond.telemetry.generator import TelemetryGenerator


def _require_no_parameters(parameters: Mapping[str, object]) -> Mapping[str, object]:
    if parameters:
        raise ValueError("This command does not accept parameters.")
    return {}


class CommandProcessor:
    """Command application service shared by future user interfaces."""

    def __init__(
        self,
        spacecraft: SpacecraftState,
        telemetry_generator: TelemetryGenerator,
        registry: CommandRegistry | None = None,
    ) -> None:
        self.spacecraft = spacecraft
        self.telemetry_generator = telemetry_generator
        self.registry = registry if registry is not None else CommandRegistry()
        if registry is None:
            self._register_builtin_commands()
        self._results: list[CommandResult] = []

    @property
    def results(self) -> tuple[CommandResult, ...]:
        return tuple(self._results)

    def _register_builtin_commands(self) -> None:
        def get_state(
            parameters: Mapping[str, object], context: CommandContext
        ) -> Mapping[str, object]:
            del parameters
            return context.spacecraft.snapshot()

        def request_telemetry(
            parameters: Mapping[str, object], context: CommandContext
        ) -> Mapping[str, object]:
            del parameters
            packet = context.telemetry_generator.generate(
                context.spacecraft.status,
                context.simulated_time_s,
                source=context.spacecraft.spacecraft_id,
            )
            return {"telemetry": packet.to_dict()}

        def validate_transition(
            parameters: Mapping[str, object],
        ) -> Mapping[str, object]:
            if set(parameters) != {"target_state"}:
                raise ValueError("Expected exactly one 'target_state' parameter.")
            value = parameters["target_state"]
            if not isinstance(value, str):
                raise ValueError("target_state must be a known state string.")
            try:
                target = OperationalStatus(value)
            except ValueError as exc:
                raise ValueError(f"Unknown operational state: {value}") from exc
            if not self.spacecraft.can_transition_to(target):
                raise ValueError(
                    f"Transition to {target.value} is not allowed from "
                    f"{self.spacecraft.status.value}."
                )
            return {"target_state": target.value}

        def transition_state(
            parameters: Mapping[str, object], context: CommandContext
        ) -> Mapping[str, object]:
            target = OperationalStatus(str(parameters["target_state"]))
            context.spacecraft.transition_to(target)
            return context.spacecraft.snapshot()

        self.registry.register(
            "get_state",
            _require_no_parameters,
            get_state,
            description="Read the current generic simulated spacecraft state.",
            syntax="get_state",
            valid_example="get_state",
            expected_response=(
                "A spacecraft state snapshot at the current virtual time."
            ),
        )
        self.registry.register(
            "request_telemetry",
            _require_no_parameters,
            request_telemetry,
            description="Generate one simulated telemetry packet.",
            syntax="request_telemetry",
            valid_example="request_telemetry",
            expected_response=(
                "A simulated telemetry packet delivered after the modeled link delay."
            ),
        )
        self.registry.register(
            "transition_state",
            validate_transition,
            transition_state,
            description="Request a validated generic spacecraft state transition.",
            syntax="transition_state <target_state>",
            required_parameters=(
                {
                    "name": "target_state",
                    "type": "string",
                    "allowed_values": [status.value for status in OperationalStatus],
                    "description": (
                        "Target state; the transition table is checked when processed."
                    ),
                },
            ),
            valid_example="transition_state degraded",
            expected_response=(
                "Accepted transition result or a validation rejection from the "
                "simulation engine."
            ),
        )

    def process(self, command: Command, simulated_time_s: float) -> CommandResult:
        try:
            definition = self.registry.get(command.command_type)
            parameters = definition.validator(command.parameters)
            context = CommandContext(
                spacecraft=self.spacecraft,
                telemetry_generator=self.telemetry_generator,
                simulated_time_s=simulated_time_s,
            )
            data = definition.action(parameters, context)
        except (TypeError, ValueError, UnknownCommandError) as exc:
            result = CommandResult(
                command_id=command.command_id,
                accepted=False,
                message="Command rejected.",
                error=f"{type(exc).__name__}: {exc}",
            )
        except Exception as exc:
            result = CommandResult(
                command_id=command.command_id,
                accepted=False,
                message="Command processing failed.",
                error=f"{type(exc).__name__}: {exc}",
            )
        else:
            result = CommandResult(
                command_id=command.command_id,
                accepted=True,
                message="Command processed.",
                data=data,
            )
        self._results.append(result)
        return result
