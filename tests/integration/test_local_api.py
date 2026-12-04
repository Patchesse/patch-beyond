"""Black-box checks for the loopback API and its simulation adapter."""

import json
from collections.abc import Iterator
from concurrent.futures import ThreadPoolExecutor
from threading import Thread
from typing import Any
from urllib.error import HTTPError
from urllib.request import Request, urlopen

import pytest

from patch_beyond.api.server import SimulationApiServer
from patch_beyond.api.service import SimulationApi


@pytest.fixture
def api_url() -> Iterator[str]:
    server = SimulationApiServer(("127.0.0.1", 0), SimulationApi())
    thread = Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        yield f"http://127.0.0.1:{server.server_port}"
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=2)


def _request(
    base_url: str,
    method: str,
    path: str,
    *,
    body: dict[str, object] | None = None,
    token: str | None = None,
) -> tuple[int, dict[str, Any]]:
    headers = {"Accept": "application/json"}
    payload = None
    if body is not None:
        headers["Content-Type"] = "application/json"
        payload = json.dumps(body).encode("utf-8")
    if token is not None:
        headers["Authorization"] = f"Bearer {token}"
    request = Request(base_url + path, data=payload, headers=headers, method=method)
    try:
        with urlopen(request, timeout=2) as response:
            return response.status, json.loads(response.read())
    except HTTPError as response:
        return response.code, json.loads(response.read())


def _reset(base_url: str, **options: object) -> tuple[str, dict[str, Any]]:
    status, response = _request(
        base_url, "POST", "/api/v1/simulation/reset", body=options
    )
    assert status == 200
    data = response["data"]
    return data["session_token"], data


def test_health_reset_and_authenticated_state(api_url: str) -> None:
    status, health = _request(api_url, "GET", "/health")
    assert status == 200
    assert health["data"]["session_initialized"] is False

    status, error = _request(api_url, "GET", "/api/v1/simulation/state")
    assert status == 409
    assert error["error"]["code"] == "session_not_initialized"

    token, reset = _reset(api_url)
    assert reset["state"]["simulation"]["status"] == "paused"
    assert reset["state"]["simulation"]["current_time_s"] == 0.0

    status, error = _request(api_url, "GET", "/api/v1/simulation/state")
    assert status == 401
    assert error["error"]["code"] == "unauthorized"
    status, state = _request(api_url, "GET", "/api/v1/simulation/state", token=token)
    assert status == 200
    assert state["data"]["spacecraft"]["operational_status"] == "nominal"


def test_command_catalog_matches_the_supported_allow_list(api_url: str) -> None:
    token, _ = _reset(api_url)
    status, response = _request(api_url, "GET", "/api/v1/commands/catalog", token=token)
    assert status == 200
    commands = response["data"]["commands"]
    assert [item["command_type"] for item in commands] == [
        "get_state",
        "request_telemetry",
        "transition_state",
    ]
    transition = commands[-1]
    assert transition["required_parameters"][0]["name"] == "target_state"
    assert transition["valid_example"] == "transition_state degraded"


def test_validation_and_auth_errors_are_structured(api_url: str) -> None:
    token, _ = _reset(api_url)
    status, error = _request(
        api_url,
        "POST",
        "/api/v1/simulation/time-scale",
        body={"factor": True},
        token=token,
    )
    assert status == 422
    assert error["error"]["code"] == "invalid_request"
    assert isinstance(error["error"]["message"], str)

    status, error = _request(
        api_url,
        "POST",
        "/api/v1/simulation/reset",
        body={},
    )
    assert status == 401
    assert error["error"]["code"] == "unauthorized"


def test_invalid_json_returns_the_common_error_envelope(api_url: str) -> None:
    request = Request(
        api_url + "/health",
        data=b"{",
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with pytest.raises(HTTPError) as raised:
        urlopen(request, timeout=2)
    assert raised.value.code == 400
    payload = json.loads(raised.value.read())
    assert payload["error"]["code"] == "invalid_json"
    assert isinstance(payload["error"]["message"], str)


def test_command_is_idempotent_and_completes_at_modeled_round_trip_time(
    api_url: str,
) -> None:
    token, scenario = _reset(api_url, distance_km=299_792.458, processing_seconds=0.25)
    assert scenario["state"]["link"]["distance_km"] == 299_792.458
    assert scenario["state"]["link"]["one_way_s"] == 1.0
    assert scenario["state"]["link"]["processing_s"] == 0.25
    assert scenario["state"]["link"]["round_trip_s"] == 2.25
    command_body = {
        "request_id": "ui-command-1",
        "command_type": "request_telemetry",
        "parameters": {},
    }
    status, submitted = _request(
        api_url, "POST", "/api/v1/commands", body=command_body, token=token
    )
    assert status == 200
    command_id = submitted["data"]["command"]["command_id"]
    assert submitted["data"]["command"]["scheduled_arrival_time_s"] == 1.0
    assert submitted["data"]["command"]["status"] == "in_transit"

    status, replayed = _request(
        api_url, "POST", "/api/v1/commands", body=command_body, token=token
    )
    assert status == 200
    assert replayed["data"]["replayed"] is True
    assert replayed["data"]["command"]["command_id"] == command_id

    conflict_body = {**command_body, "command_type": "get_state"}
    status, conflict = _request(
        api_url, "POST", "/api/v1/commands", body=conflict_body, token=token
    )
    assert status == 409
    assert conflict["error"]["code"] == "idempotency_conflict"

    _request(api_url, "POST", "/api/v1/simulation/next-event", body={}, token=token)
    status, processing = _request(
        api_url, "POST", "/api/v1/simulation/next-event", body={}, token=token
    )
    assert status == 200
    inbound = processing["data"]["state"]["commands"][0]
    assert inbound["status"] == "response_in_transit"
    assert inbound["response"] is None
    assert inbound["result"] is None
    status, early_telemetry = _request(api_url, "GET", "/api/v1/telemetry", token=token)
    assert status == 200
    assert early_telemetry["data"]["packets"] == []
    status, response = _request(
        api_url, "POST", "/api/v1/simulation/next-event", body={}, token=token
    )
    assert status == 200
    command = response["data"]["state"]["commands"][0]
    assert command["status"] == "completed"
    assert command["processing_status"] == "accepted"
    assert command["response_time_s"] == 2.25

    status, telemetry = _request(api_url, "GET", "/api/v1/telemetry", token=token)
    assert status == 200
    measurement = telemetry["data"]["packets"][0]["measurements"][0]
    assert measurement["name"] == "spacecraft.operational_status"
    assert measurement["unit"] == "1"
    assert measurement["provenance"] == "Simulated"
    assert telemetry["data"]["packets"][0]["source"] == "SIM-SPACECRAFT-001"

    status, events = _request(api_url, "GET", "/api/v1/events", token=token)
    assert status == 200
    assert events["data"]["count"] == 3


@pytest.mark.parametrize("factor", [1, 10, 100, 1000, 10000])
def test_round_trip_stays_fixed_across_clock_scales(api_url: str, factor: int) -> None:
    token, _ = _reset(api_url)
    _request(
        api_url,
        "POST",
        "/api/v1/simulation/time-scale",
        body={"factor": factor},
        token=token,
    )
    _request(api_url, "POST", "/api/v1/simulation/resume", body={}, token=token)
    _request(
        api_url,
        "POST",
        "/api/v1/commands",
        body={
            "request_id": "scaled",
            "command_type": "request_telemetry",
            "parameters": {},
        },
        token=token,
    )
    _, before = _request(
        api_url,
        "POST",
        "/api/v1/simulation/advance",
        body={"real_seconds": 2.24 / factor},
        token=token,
    )
    assert before["data"]["state"]["commands"][0]["response_time_s"] is None
    _, after = _request(
        api_url,
        "POST",
        "/api/v1/simulation/advance",
        body={"real_seconds": 0.02 / factor},
        token=token,
    )
    assert after["data"]["state"]["commands"][0]["response_time_s"] == 2.25


def test_pause_scale_and_advance_use_virtual_engine_clock(api_url: str) -> None:
    token, _ = _reset(api_url)
    status, paused_advance = _request(
        api_url,
        "POST",
        "/api/v1/simulation/advance",
        body={"real_seconds": 0.5},
        token=token,
    )
    assert status == 200
    assert paused_advance["data"]["state"]["simulation"]["current_time_s"] == 0

    _request(
        api_url,
        "POST",
        "/api/v1/simulation/time-scale",
        body={"factor": 10},
        token=token,
    )
    _request(api_url, "POST", "/api/v1/simulation/resume", body={}, token=token)
    status, advanced = _request(
        api_url,
        "POST",
        "/api/v1/simulation/advance",
        body={"real_seconds": 0.1},
        token=token,
    )
    assert status == 200
    assert advanced["data"]["state"]["simulation"]["current_time_s"] == 1.0
    assert advanced["data"]["state"]["simulation"]["real_time_elapsed_s"] == 0.6

    _request(api_url, "POST", "/api/v1/simulation/pause", body={}, token=token)
    status, state = _request(api_url, "GET", "/api/v1/simulation/state", token=token)
    assert status == 200
    assert state["data"]["simulation"]["status"] == "paused"
    assert state["data"]["simulation"]["time_scale"] == 10.0

    status, accelerated = _request(
        api_url,
        "POST",
        "/api/v1/simulation/time-scale",
        body={"factor": 10_000},
        token=token,
    )
    assert status == 200
    assert accelerated["data"]["simulation"]["time_scale"] == 10_000.0
    status, error = _request(
        api_url,
        "POST",
        "/api/v1/simulation/time-scale",
        body={"factor": 10_000.1},
        token=token,
    )
    assert status == 422
    assert error["error"]["code"] == "invalid_request"


def test_commands_keep_submission_order_and_engine_validation_errors(
    api_url: str,
) -> None:
    token, _ = _reset(api_url, distance_km=299_792.458, processing_seconds=0.25)
    for request_id, command_type, parameters in (
        ("ordered-1", "transition_state", {"target_state": "degraded"}),
        ("ordered-2", "transition_state", {"target_state": "safe_mode"}),
        ("ordered-3", "unsupported_virtual_command", {}),
    ):
        status, response = _request(
            api_url,
            "POST",
            "/api/v1/commands",
            body={
                "request_id": request_id,
                "command_type": command_type,
                "parameters": parameters,
            },
            token=token,
        )
        assert status == 200
        assert response["data"]["command"]["submission_time_s"] == 0.0

    _request(api_url, "POST", "/api/v1/simulation/resume", body={}, token=token)
    status, advanced = _request(
        api_url,
        "POST",
        "/api/v1/simulation/advance",
        body={"real_seconds": 2.25},
        token=token,
    )
    assert status == 200
    state = advanced["data"]["state"]
    assert state["spacecraft"]["operational_status"] == "safe_mode"
    commands = state["commands"]
    assert [command["status"] for command in commands] == [
        "completed",
        "completed",
        "rejected",
    ]
    assert commands[0]["command_id"] == "CMD-000001"
    assert commands[1]["command_id"] == "CMD-000002"
    assert commands[2]["validation_errors"]
    assert len(advanced["data"]["processed_events"]) == 9


def test_concurrent_retries_with_same_request_id_create_one_command(
    api_url: str,
) -> None:
    token, _ = _reset(api_url)
    body = {
        "request_id": "same-request",
        "command_type": "get_state",
        "parameters": {},
    }

    def submit(_: int) -> dict[str, Any]:
        status, response = _request(
            api_url, "POST", "/api/v1/commands", body=body, token=token
        )
        assert status == 200
        return response

    with ThreadPoolExecutor(max_workers=6) as pool:
        responses = list(pool.map(submit, range(6)))
    command_ids = {response["data"]["command"]["command_id"] for response in responses}
    assert len(command_ids) == 1
    assert sum(not response["data"]["replayed"] for response in responses) == 1


def test_server_refuses_non_loopback_binding() -> None:
    with pytest.raises(ValueError, match="127.0.0.1"):
        SimulationApiServer(("0.0.0.0", 0), SimulationApi())
