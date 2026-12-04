"""In-process ground-to-spacecraft link simulated with discrete events."""

from collections.abc import Mapping
from dataclasses import dataclass

from patch_beyond.commands.command import Command, CommandResult
from patch_beyond.commands.processor import CommandProcessor
from patch_beyond.communications.latency import one_way_light_time_s
from patch_beyond.communications.message import Message
from patch_beyond.simulation.clock import seconds_to_nanoseconds_ceil
from patch_beyond.simulation.engine import SimulationEngine
from patch_beyond.simulation.event import Event
from patch_beyond.spacecraft.state import SpacecraftState

_COMMAND_ARRIVAL = "communication.command_arrival"
_PROCESSING_COMPLETE = "communication.processing_complete"
_RESPONSE_ARRIVAL = "communication.response_arrival"


@dataclass(frozen=True)
class CommunicationOutcome:
    command_id: str
    response_message_id: str
    command_result: CommandResult
    received_time_s: float

    def to_dict(self) -> dict[str, object]:
        return {
            "command_id": self.command_id,
            "response_message_id": self.response_message_id,
            "command_result": self.command_result.to_dict(),
            "received_time_s": self.received_time_s,
        }


class CommunicationLink:
    """Queue all signal arrivals; no sockets or external communication are used."""

    ground_station_name = "Virtual Ground Station"

    def __init__(
        self,
        engine: SimulationEngine,
        spacecraft: SpacecraftState,
        command_processor: CommandProcessor,
        distance_m: float,
        processing_duration_s: float = 0.0,
    ) -> None:
        self.engine = engine
        self.spacecraft = spacecraft
        self.command_processor = command_processor
        self.distance_m = distance_m
        self.processing_duration_s = processing_duration_s
        self.one_way_latency_s = one_way_light_time_s(distance_m)
        self._one_way_latency_ns = seconds_to_nanoseconds_ceil(
            self.one_way_latency_s, name="one_way_latency_s"
        )
        self._processing_duration_ns = seconds_to_nanoseconds_ceil(
            processing_duration_s, name="processing_duration_s"
        )
        self._message_sequence = 0
        self._commands: dict[str, Command] = {}
        self._command_sequences: dict[str, int] = {}
        self._messages: dict[str, Message] = {}
        self._results: dict[str, CommandResult] = {}
        self._outcomes: list[CommunicationOutcome] = []
        self.engine.register_handler(_COMMAND_ARRIVAL, self._on_command_arrival)
        self.engine.register_handler(_PROCESSING_COMPLETE, self._on_processing_complete)
        self.engine.register_handler(_RESPONSE_ARRIVAL, self._on_response_arrival)

    @property
    def outcomes(self) -> tuple[CommunicationOutcome, ...]:
        return tuple(self._outcomes)

    @property
    def command_results(self) -> dict[str, CommandResult]:
        """Return a snapshot of commands processed by the virtual spacecraft."""
        return dict(self._results)

    @property
    def messages(self) -> tuple[Message, ...]:
        return tuple(self._messages.values())

    def send_command(self, command: Command) -> Message:
        if command.sent_time_ns != self.engine.clock.now_ns:
            raise ValueError("Command send time must match the current virtual time.")
        if command.command_id in self._commands:
            raise ValueError(f"Duplicate command_id: {command.command_id}")
        next_sequence = self._message_sequence + 1
        outbound = Message(
            message_id=f"message-out-{next_sequence:06d}",
            message_type="virtual_command",
            source=self.ground_station_name,
            destination=self.spacecraft.spacecraft_id,
            created_time_s=self.engine.clock.now_s,
            payload={"command_id": command.command_id},
        )
        arrival_ns = self.engine.clock.now_ns + self._one_way_latency_ns
        self.engine.schedule_event_at_ns(
            _COMMAND_ARRIVAL,
            arrival_ns,
            {"message_id": outbound.message_id},
        )
        self._message_sequence = next_sequence
        self._commands[command.command_id] = command
        self._command_sequences[command.command_id] = next_sequence
        self._messages[outbound.message_id] = outbound
        return outbound

    def _on_command_arrival(self, event: Event, engine: SimulationEngine) -> None:
        message_id = self._event_payload_string(event, "message_id")
        message = self._messages[message_id]
        command_id = str(message.payload["command_id"])
        processing_complete_ns = engine.clock.now_ns + self._processing_duration_ns
        engine.schedule_event_at_ns(
            _PROCESSING_COMPLETE,
            processing_complete_ns,
            {"command_id": command_id},
        )

    def _on_processing_complete(self, event: Event, engine: SimulationEngine) -> None:
        command_id = self._event_payload_string(event, "command_id")
        command = self._commands[command_id]
        result = self.command_processor.process(command, engine.clock.now_s)
        self._results[command_id] = result
        command_sequence = self._command_sequences[command_id]
        response_id = f"message-return-{command_sequence:06d}"
        response = Message(
            message_id=response_id,
            message_type="virtual_response",
            source=self.spacecraft.spacecraft_id,
            destination=self.ground_station_name,
            created_time_s=engine.clock.now_s,
            payload={"command_id": command_id, "result": result.to_dict()},
        )
        self._messages[response.message_id] = response
        response_arrival_ns = engine.clock.now_ns + self._one_way_latency_ns
        engine.schedule_event_at_ns(
            _RESPONSE_ARRIVAL,
            response_arrival_ns,
            {"message_id": response.message_id},
        )

    def _on_response_arrival(self, event: Event, engine: SimulationEngine) -> None:
        message_id = self._event_payload_string(event, "message_id")
        message = self._messages[message_id]
        command_id = str(message.payload["command_id"])
        result = self._results[command_id]
        self._outcomes.append(
            CommunicationOutcome(
                command_id=command_id,
                response_message_id=message_id,
                command_result=result,
                received_time_s=engine.clock.now_s,
            )
        )

    @staticmethod
    def _event_payload_string(event: Event, key: str) -> str:
        payload = event.payload
        if not isinstance(payload, Mapping):
            raise TypeError("Event payload must be a mapping.")
        value = payload.get(key)
        if not isinstance(value, str):
            raise ValueError(f"Event payload field '{key}' must be a string.")
        return value
