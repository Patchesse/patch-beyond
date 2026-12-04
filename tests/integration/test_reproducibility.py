import json
from pathlib import Path

from patch_beyond.cli import main, run_demo


def test_same_inputs_produce_identical_demo_results() -> None:
    first = run_demo(299_792.458, 0.25)
    second = run_demo(299_792.458, 0.25)
    assert first == second
    assert json.dumps(first, sort_keys=True, allow_nan=False) == json.dumps(
        second, sort_keys=True, allow_nan=False
    )


def test_demo_has_no_pending_events_and_reaches_round_trip_minimum() -> None:
    result = run_demo(299_792.458, 0.5)
    response = result["response"]
    assert isinstance(response, dict)
    propagation = result["propagation"]
    assert isinstance(propagation, dict)
    assert response["received_time_s"] == propagation["minimum_round_trip_s"]
    assert result["pending_event_count"] == 0


def test_cli_exports_deterministic_json_file(tmp_path: Path) -> None:
    output_path = tmp_path / "phase-a-result.json"
    assert main(["--json-output", str(output_path)]) == 0
    result = json.loads(output_path.read_text(encoding="utf-8"))
    assert result["model_version"]
