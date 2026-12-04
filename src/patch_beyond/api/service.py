"""Thread-safe local API adapter around the Phase A simulation engine."""

from __future__ import annotations

import hmac
import json
import math
import secrets
from collections.abc import Mapping
from dataclasses import dataclass, field
from threading import RLock

from patch_beyond.commands.command import Command, CommandResult
from patch_beyond.commands.processor import CommandProcessor
from patch_beyond.communications.latency import round_trip_time_s
from patch_beyond.communications.link import CommunicationLink, CommunicationOutcome
from patch_beyond.physics.units import kilometers_to_meters
from patch_beyond.simulation.clock import (
    VirtualClock,
    nanoseconds_to_seconds,
    seconds_to_nanoseconds_ceil,
)
from patch_beyond.simulation.engine import SimulationEngine
from patch_beyond.spacecraft.state import SpacecraftState
from patch_beyond.telemetry.generator import TelemetryGenerator


class ApiError(Exception):
    """An expected error with an HTTP status and stable machine-readable code."""

    def __init__(self, status: int, code: str, message: str) -> None:
        super().__init__(message)
        self.status = status
        self.code = code
        self.message = message


@dataclass
class CommandRecord:
    request_id: str
    command_id: str
    command_type: str
    parameters: dict[str, object]
    submission_time_s: float
    scheduled_arrival_time_s: float
    scheduled_arrival_time_ns: int
    status: str = "in_transit"
    processing_status: str = "queued"
    response: str | None = None
    validation_errors: list[str] = field(default_factory=list)
    result: dict[str, object] | None = None
    response_time_s: float | None = None

    def to_dict(self) -> dict[str, object]:
        return {
            "request_id": self.request_id,
            "command_id": self.command_id,
            "command_type": self.command_type,
            "parameters": self.parameters,
            "submission_time_s": self.submission_time_s,
            "status": self.status,
            "scheduled_arrival_time_s": self.scheduled_arrival_time_s,
            "processing_status": self.processing_status,
            "response": self.response,
            "validation_errors": list(self.validation_errors),
            "result": self.result,
            "response_time_s": self.response_time_s,
        }


class SimulationApi:
    """Expose the existing deterministic engine to a loopback HTTP client.

    Every request touching session data is serialized by one re-entrant lock.
    Command idempotency keys are scoped to a session and bind to a request body.
    """

    def __init__(self) -> None:
        self._lock = RLock()
        self._session_sequence = 0
        self._session_token: str | None = None
        self._session_id: str | None = None
        self._clock: VirtualClock | None = None
        self._engine: SimulationEngine | None = None
        self._spacecraft: SpacecraftState | None = None
        self._telemetry: TelemetryGenerator | None = None
        self._processor: CommandProcessor | None = None
        self._link: CommunicationLink | None = None
        self._command_sequence = 0
        self._commands: dict[str, CommandRecord] = {}
        self._idempotency: dict[str, tuple[str, str]] = {}

    def handle_request(
        self,
        method: str,
        path: str,
        authorization: str | None,
        body: Mapping[str, object],
    ) -> tuple[int, dict[str, object]]:
        """Handle one already-parsed request and return its JSON envelope."""
        try:
            with self._lock:
                self._authorize(path, authorization)
                payload = self._dispatch(method, path, body)
            return 200, {"data": payload}
        except ApiError as exc:
            return exc.status, {"error": {"code": exc.code, "message": exc.message}}

    def _authorize(self, path: str, authorization: str | None) -> None:
        if path == "/health":
            return
        if path == "/api/v1/simulation/reset" and self._session_token is None:
            return
        if self._session_token is None:
            raise ApiError(409, "session_not_initialized", "Reset a session first.")
        expected = f"Bearer {self._session_token}"
        if authorization is None or not hmac.compare_digest(authorization, expected):
            raise ApiError(401, "unauthorized", "A valid session token is required.")

    def _dispatch(
        self, method: str, path: str, body: Mapping[str, object]
    ) -> dict[str, object]:
        if method == "GET" and path == "/health":
            return {
                "status": "ok",
                "api_version": "1.0",
                "session_initialized": self._session_token is not None,
            }
        if method == "GET" and path == "/api/v1/simulation/state":
            return self._state()
        if method == "GET" and path == "/api/v1/telemetry":
            return self._telemetry_payload()
        if method == "GET" and path == "/api/v1/events":
            return self._events_payload()
        if method == "GET" and path == "/api/v1/commands/catalog":
            return self._command_catalog()
        if method != "POST":
            raise ApiError(
                405, "method_not_allowed", "Only GET and POST are supported."
            )
        if path == "/api/v1/simulation/reset":
            return self._reset(body)
        if path == "/api/v1/simulation/pause":
            self._require_no_fields(body)
            self._require_simulation().clock.pause()
            return self._state()
        if path == "/api/v1/simulation/resume":
            self._require_no_fields(body)
            self._require_simulation().clock.resume()
            return self._state()
        if path == "/api/v1/simulation/advance":
            return self._advance(body)
        if path == "/api/v1/simulation/next-event":
            self._require_no_fields(body)
            simulation = self._require_simulation()
            record = simulation.engine.process_next_event()
            self._refresh_command_records()
            return {
                "event": record.to_dict() if record is not None else None,
                "state": self._state(),
            }
        if path == "/api/v1/simulation/time-scale":
            self._require_fields(body, {"factor"})
            factor = self._number(
                body["factor"], "factor", minimum=0.01, maximum=10_000
            )
            self._require_simulation().clock.set_acceleration_factor(factor)
            return self._state()
        if path == "/api/v1/commands":
            return self._submit_command(body)
        raise ApiError(404, "not_found", "The requested API route does not exist.")

    def _reset(self, body: Mapping[str, object]) -> dict[str, object]:
        allowed = {"distance_km", "processing_seconds"}
        if set(body) - allowed:
            raise ApiError(
                422, "invalid_request", "Reset contains an unsupported field."
            )
        distance_km = self._number(
            body.get("distance_km", 299_792.458), "distance_km", minimum=0
        )
        processing_seconds = self._number(
            body.get("processing_seconds", 0.25), "processing_seconds", minimum=0
        )
        try:
            distance_m = kilometers_to_meters(distance_km)
            clock = VirtualClock()
            clock.pause()
            engine = SimulationEngine(clock)
            spacecraft = SpacecraftState()
            telemetry = TelemetryGenerator()
            processor = CommandProcessor(spacecraft, telemetry)
            link = CommunicationLink(
                engine,
                spacecraft,
                processor,
                distance_m,
                processing_seconds,
            )
        except (OverflowError, TypeError, ValueError, RuntimeError) as exc:
            raise ApiError(422, "invalid_request", str(exc)) from exc

        self._session_sequence += 1
        self._session_id = f"SESSION-{self._session_sequence:06d}"
        self._session_token = secrets.token_urlsafe(32)
        self._clock = clock
        self._engine = engine
        self._spacecraft = spacecraft
        self._telemetry = telemetry
        self._processor = processor
        self._link = link
        self._command_sequence = 0
        self._commands.clear()
        self._idempotency.clear()
        return {
            "session_id": self._session_id,
            "session_token": self._session_token,
            "state": self._state(),
        }

    def _advance(self, body: Mapping[str, object]) -> dict[str, object]:
        self._require_fields(body, {"real_seconds"})
        real_seconds = self._number(
            body["real_seconds"], "real_seconds", minimum=0, maximum=86_400
        )
        simulation = self._require_simulation()
        try:
            records = simulation.engine.advance_real_time(real_seconds)
        except (OverflowError, TypeError, ValueError) as exc:
            raise ApiError(422, "invalid_request", str(exc)) from exc
        except RuntimeError as exc:
            raise ApiError(409, "simulation_error", str(exc)) from exc
        self._refresh_command_records()
        return {
            "state": self._state(),
            "processed_events": [record.to_dict() for record in records],
        }

    def _submit_command(self, body: Mapping[str, object]) -> dict[str, object]:
        self._require_fields(body, {"request_id", "command_type", "parameters"})
        request_id = self._string(body["request_id"], "request_id", maximum=80)
        command_type = self._string(body["command_type"], "command_type", maximum=80)
        parameters_value = body["parameters"]
        if not isinstance(parameters_value, Mapping):
            raise ApiError(422, "invalid_request", "parameters must be a JSON object.")
        parameters = dict(parameters_value)
        try:
            fingerprint = json.dumps(
                {"command_type": command_type, "parameters": parameters},
                sort_keys=True,
                separators=(",", ":"),
                allow_nan=False,
            )
        except (TypeError, ValueError) as exc:
            raise ApiError(
                422, "invalid_request", "parameters must contain JSON values."
            ) from exc

        previous = self._idempotency.get(request_id)
        if previous is not None:
            prior_fingerprint, command_id = previous
            if prior_fingerprint != fingerprint:
                raise ApiError(
                    409,
                    "idempotency_conflict",
                    "request_id was already used with a different command.",
                )
            return {
                "command": self._commands[command_id].to_dict(),
                "replayed": True,
            }

        simulation = self._require_simulation()
        self._command_sequence += 1
        command_id = f"CMD-{self._command_sequence:06d}"
        try:
            command = Command(
                command_id=command_id,
                command_type=command_type,
                parameters=parameters,
                sent_time_s=simulation.clock.now_s,
            )
            simulation.link.send_command(command)
            arrival_ns = simulation.clock.now_ns + seconds_to_nanoseconds_ceil(
                simulation.link.one_way_latency_s, name="one_way_latency_s"
            )
            scheduled_arrival = nanoseconds_to_seconds(arrival_ns)
        except (OverflowError, TypeError, ValueError) as exc:
            self._command_sequence -= 1
            raise ApiError(422, "invalid_request", str(exc)) from exc

        record = CommandRecord(
            request_id=request_id,
            command_id=command_id,
            command_type=command_type,
            parameters=parameters,
            submission_time_s=simulation.clock.now_s,
            scheduled_arrival_time_s=scheduled_arrival,
            scheduled_arrival_time_ns=arrival_ns,
        )
        self._commands[command_id] = record
        self._idempotency[request_id] = (fingerprint, command_id)
        return {"command": record.to_dict(), "replayed": False}

    def _state(self) -> dict[str, object]:
        simulation = self._require_simulation()
        pending = simulation.engine.pending_events
        spacecraft = simulation.spacecraft.snapshot()
        self._refresh_command_records()
        return {
            "session_id": self._session_id,
            "simulation": {
                "current_time_s": simulation.clock.now_s,
                "real_time_elapsed_s": simulation.clock.real_time_elapsed_s,
                "status": "paused" if simulation.clock.is_paused else "running",
                "time_scale": simulation.clock.acceleration_factor,
                "pending_event_count": len(pending),
                "next_scheduled_event": pending[0].to_dict() if pending else None,
            },
            "spacecraft": spacecraft,
            "link": {
                "ground_station": "SIM-EARTH-001",
                "target": spacecraft["spacecraft_id"],
                "distance_km": simulation.link.distance_m / 1000,
                "one_way_s": simulation.link.one_way_latency_s,
                "processing_s": simulation.link.processing_duration_s,
                "round_trip_s": round_trip_time_s(
                    simulation.link.distance_m, simulation.link.processing_duration_s
                ),
            },
            "commands": [record.to_dict() for record in self._commands.values()],
        }

    def _events_payload(self) -> dict[str, object]:
        simulation = self._require_simulation()
        history = [record.to_dict() for record in simulation.engine.event_records]
        return {"count": len(history), "items": history}

    def _telemetry_payload(self) -> dict[str, object]:
        simulation = self._require_simulation()
        packets: list[dict[str, object]] = []
        for outcome in simulation.link.outcomes:
            packet = outcome.command_result.data.get("telemetry")
            if isinstance(packet, Mapping):
                packets.append(dict(packet))
        return {
            "session_id": self._session_id,
            "count": len(packets),
            "packets": packets,
        }

    def _command_catalog(self) -> dict[str, object]:
        simulation = self._require_simulation()
        return {"commands": list(simulation.processor.registry.command_catalog)}

    def _refresh_command_records(self) -> None:
        if self._link is None or self._engine is None:
            return
        results: dict[str, CommandResult] = self._link.command_results
        outcomes: dict[str, CommunicationOutcome] = {
            outcome.command_id: outcome for outcome in self._link.outcomes
        }
        for record in self._commands.values():
            outcome = outcomes.get(record.command_id)
            command_result = results.get(record.command_id)
            if outcome is not None:
                self._apply_command_result(record, outcome.command_result)
                record.status = (
                    "completed" if outcome.command_result.accepted else "rejected"
                )
                record.response_time_s = outcome.received_time_s
                continue
            if command_result is not None:
                record.status = "response_in_transit"
                record.processing_status = "processed"
                continue
            if self._engine.clock.now_ns >= record.scheduled_arrival_time_ns:
                record.status = "processing"
                record.processing_status = "processing"
            else:
                record.status = "in_transit"
                record.processing_status = "queued"

    @staticmethod
    def _apply_command_result(record: CommandRecord, result: CommandResult) -> None:
        record.processing_status = "accepted" if result.accepted else "rejected"
        record.response = result.message
        record.result = result.to_dict()
        record.validation_errors = [result.error] if result.error is not None else []

    def _require_simulation(self) -> _SimulationParts:
        clock = self._clock
        engine = self._engine
        spacecraft = self._spacecraft
        telemetry = self._telemetry
        processor = self._processor
        link = self._link
        if (
            clock is None
            or engine is None
            or spacecraft is None
            or telemetry is None
            or processor is None
            or link is None
        ):
            raise ApiError(409, "session_not_initialized", "Reset a session first.")
        return _SimulationParts(
            clock=clock,
            engine=engine,
            spacecraft=spacecraft,
            telemetry=telemetry,
            processor=processor,
            link=link,
        )

    @staticmethod
    def _require_fields(
        body: Mapping[str, object], required: set[str], optional: set[str] | None = None
    ) -> None:
        allowed = required | (optional or set())
        if required - set(body) or set(body) - allowed:
            raise ApiError(
                422, "invalid_request", "Request fields are missing or unsupported."
            )

    @classmethod
    def _require_no_fields(cls, body: Mapping[str, object]) -> None:
        cls._require_fields(body, set())

    @staticmethod
    def _number(
        value: object,
        field_name: str,
        *,
        minimum: float | None = None,
        maximum: float | None = None,
    ) -> float:
        if isinstance(value, bool) or not isinstance(value, (int, float)):
            raise ApiError(422, "invalid_request", f"{field_name} must be a number.")
        try:
            number = float(value)
        except OverflowError as exc:
            raise ApiError(
                422, "invalid_request", f"{field_name} is out of range."
            ) from exc
        if not math.isfinite(number):
            raise ApiError(422, "invalid_request", f"{field_name} must be finite.")
        if minimum is not None and number < minimum:
            raise ApiError(
                422, "invalid_request", f"{field_name} is below its minimum."
            )
        if maximum is not None and number > maximum:
            raise ApiError(422, "invalid_request", f"{field_name} exceeds its maximum.")
        return number

    @staticmethod
    def _string(value: object, field_name: str, *, maximum: int) -> str:
        if not isinstance(value, str) or not value.strip() or len(value) > maximum:
            raise ApiError(
                422,
                "invalid_request",
                f"{field_name} must be a non-empty string of at most "
                f"{maximum} characters.",
            )
        return value.strip()


@dataclass(frozen=True)
class _SimulationParts:
    clock: VirtualClock
    engine: SimulationEngine
    spacecraft: SpacecraftState
    telemetry: TelemetryGenerator
    processor: CommandProcessor
    link: CommunicationLink
