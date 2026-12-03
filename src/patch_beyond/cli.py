"""Command-line demonstration for the offline Phase A simulation engine."""

import argparse
import json
import sys
from collections.abc import Sequence
from pathlib import Path

from patch_beyond import MODEL_VERSION
from patch_beyond.commands.command import Command
from patch_beyond.commands.processor import CommandProcessor
from patch_beyond.communications.latency import (
    one_way_light_time_s,
    round_trip_time_s,
)
from patch_beyond.communications.link import CommunicationLink
from patch_beyond.physics.units import kilometers_to_meters
from patch_beyond.simulation.clock import VirtualClock
from patch_beyond.simulation.engine import SimulationEngine
from patch_beyond.spacecraft.state import SpacecraftState
from patch_beyond.telemetry.generator import TelemetryGenerator


def run_demo(
    distance_km: float = 299_792.458,
    processing_seconds: float = 0.25,
) -> dict[str, object]:
    """Run a deterministic command and telemetry round trip entirely offline."""
    distance_m = kilometers_to_meters(distance_km)
    expected_total_s = round_trip_time_s(distance_m, processing_seconds)
    one_way_s = one_way_light_time_s(distance_m)

    clock = VirtualClock()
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
    command = Command(
        command_id="CMD-000001",
        command_type="request_telemetry",
        parameters={},
        sent_time_s=clock.now_s,
    )
    link.send_command(command)
    engine.run()
    if len(link.outcomes) != 1:
        raise RuntimeError("The demonstration did not receive its command response.")
    outcome = link.outcomes[0]
    if outcome.received_time_s < expected_total_s:
        raise RuntimeError("The response arrived before the modeled round-trip time.")

    return {
        "model_version": MODEL_VERSION,
        "configuration": {
            "distance_km": distance_km,
            "processing_seconds": processing_seconds,
            "time_resolution_ns": 1,
        },
        "propagation": {
            "one_way_light_time_s": one_way_s,
            "minimum_round_trip_s": expected_total_s,
        },
        "clock": {
            "simulated_end_time_s": clock.now_s,
            "real_time_elapsed_s": clock.real_time_elapsed_s,
        },
        "spacecraft": spacecraft.snapshot(),
        "events": [record.to_dict() for record in engine.event_records],
        "response": outcome.to_dict(),
        "pending_event_count": len(engine.pending_events),
    }


def _render_text(result: dict[str, object]) -> str:
    response = result["response"]
    if not isinstance(response, dict):
        raise TypeError("Demo response has an unexpected structure.")
    command_result = response["command_result"]
    if not isinstance(command_result, dict):
        raise TypeError("Command result has an unexpected structure.")
    data = command_result["data"]
    if not isinstance(data, dict):
        raise TypeError("Command result data has an unexpected structure.")
    telemetry = data.get("telemetry")
    if not isinstance(telemetry, dict):
        raise TypeError("Telemetry result has an unexpected structure.")
    measurements = telemetry.get("measurements")
    if not isinstance(measurements, list) or not measurements:
        raise TypeError("Telemetry packet contains no measurements.")
    measurement = measurements[0]
    if not isinstance(measurement, dict):
        raise TypeError("Telemetry measurement has an unexpected structure.")
    config = result["configuration"]
    propagation = result["propagation"]
    clock = result["clock"]
    events = result["events"]
    if not isinstance(config, dict):
        raise TypeError("Demo configuration has an unexpected structure.")
    if not isinstance(propagation, dict):
        raise TypeError("Demo propagation has an unexpected structure.")
    if not isinstance(clock, dict):
        raise TypeError("Demo clock has an unexpected structure.")
    if not isinstance(events, list):
        raise TypeError("Demo result contains an unexpected structure.")
    return "\n".join(
        (
            "PATCH Beyond - Phase A offline simulation",
            f"Distance: {config['distance_km']} km",
            f"One-way light time: {propagation['one_way_light_time_s']} s",
            f"Command: request_telemetry ({command_result['message']})",
            f"Telemetry: {measurement['name']} = {measurement['value']} "
            f"[{measurement['provenance']}]",
            f"Response received at simulated t={response['received_time_s']} s "
            f"(minimum: {propagation['minimum_round_trip_s']} s)",
            f"Simulated end time: {clock['simulated_end_time_s']} s",
            f"Events processed: {len(events)}",
        )
    )


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Run the deterministic, offline PATCH Beyond Phase A demo."
    )
    parser.add_argument(
        "--distance-km", type=float, default=299_792.458, help="fixed link distance"
    )
    parser.add_argument(
        "--processing-seconds",
        type=float,
        default=0.25,
        help="simulated command-processing duration",
    )
    parser.add_argument(
        "--json", action="store_true", help="write the complete result as JSON"
    )
    parser.add_argument(
        "--json-output",
        type=Path,
        help="also write the complete deterministic JSON result to this path",
    )
    args = parser.parse_args(argv)
    try:
        result = run_demo(args.distance_km, args.processing_seconds)
        json_text = json.dumps(result, indent=2, sort_keys=True, allow_nan=False)
    except (OverflowError, TypeError, ValueError, RuntimeError) as exc:
        parser.error(str(exc))
    if args.json_output is not None:
        args.json_output.write_text(json_text + "\n", encoding="utf-8")
    if args.json:
        print(json_text)
    elif args.json_output is not None:
        print(f"Wrote deterministic JSON result to {args.json_output}")
    else:
        print(_render_text(result))
    return 0


if __name__ == "__main__":
    sys.exit(main())
