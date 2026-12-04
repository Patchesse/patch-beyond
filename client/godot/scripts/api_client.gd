extends Node
class_name PatchBeyondApiClient

signal request_completed(
	request_id: int,
	succeeded: bool,
	response_code: int,
	payload: Dictionary,
	error_message: String
)
signal connection_status_changed(status: String)

const LOOPBACK_URL := "http://127.0.0.1"
const MAX_SAFE_READ_RETRIES := 1

var timeout_seconds := 5.0
var connection_status := "disconnected"
var session_token := ""

var _api_port := 8765
var _next_request_id := 1
var _command_sequence := 0
var _active_mutation_request_id := -1
var _queued_mutations: Array[Dictionary] = []

func _ready() -> void:
	var configured_port := OS.get_environment("PATCH_BEYOND_API_PORT")
	if configured_port.is_valid_int():
		var parsed_port := int(configured_port)
		if parsed_port > 0 and parsed_port < 65536:
			_api_port = parsed_port

func health_check() -> int:
	return _request("GET", "/health", {}, true)

func reset_simulation() -> int:
	return _request("POST", "/api/v1/simulation/reset", {}, false)

func read_state() -> int:
	return _request("GET", "/api/v1/simulation/state", {}, true)

func pause_simulation() -> int:
	return _request("POST", "/api/v1/simulation/pause", {}, false)

func resume_simulation() -> int:
	return _request("POST", "/api/v1/simulation/resume", {}, false)

func advance_simulation(real_seconds: float) -> int:
	return _request(
		"POST",
		"/api/v1/simulation/advance",
		{"real_seconds": real_seconds},
		false
	)

func advance_to_next_event() -> int:
	return _request("POST", "/api/v1/simulation/next-event", {}, false)

func set_time_scale(factor: float) -> int:
	return _request(
		"POST", "/api/v1/simulation/time-scale", {"factor": factor}, false
	)

func submit_command(command_type: String, parameters: Dictionary) -> int:
	_command_sequence += 1
	var request_id := "godot-command-%06d" % _command_sequence
	return _request(
		"POST",
		"/api/v1/commands",
		{
			"request_id": request_id,
			"command_type": command_type,
			"parameters": parameters.duplicate(true),
		},
		false
	)

func read_telemetry() -> int:
	return _request("GET", "/api/v1/telemetry", {}, true)

func read_events() -> int:
	return _request("GET", "/api/v1/events", {}, true)

func read_command_catalog() -> int:
	return _request("GET", "/api/v1/commands/catalog", {}, true)

func has_session() -> bool:
	return not session_token.is_empty()

func _request(
	method: String,
	path: String,
	body: Dictionary,
	safe_read: bool,
	request_id: int = -1,
	attempt: int = 0
) -> int:
	if request_id < 0:
		request_id = _next_request_id
		_next_request_id += 1
	var task := {
		"request_id": request_id,
		"method": method,
		"path": path,
		"body": body.duplicate(true),
		"safe_read": safe_read,
		"attempt": attempt,
	}
	if method == "POST" and _active_mutation_request_id >= 0:
		_queued_mutations.append(task)
	else:
		_start_http_request(task)
	return request_id

func _start_http_request(task: Dictionary) -> void:
	var request_id: int = task["request_id"]
	var method: String = task["method"]
	var path: String = task["path"]
	var body: Dictionary = task["body"]
	var safe_read: bool = task["safe_read"]
	var attempt: int = task["attempt"]
	if method == "POST":
		_active_mutation_request_id = request_id
	var request := HTTPRequest.new()
	request.name = "Request_%d_%d" % [request_id, attempt]
	request.timeout = timeout_seconds
	add_child(request)
	request.request_completed.connect(
		_on_http_completed.bind(
			request_id,
			method,
			path,
			body.duplicate(true),
			safe_read,
			attempt,
			request
		)
	)
	var headers := PackedStringArray(["Accept: application/json"])
	var request_body := ""
	if method == "POST":
		headers.append("Content-Type: application/json")
		request_body = JSON.stringify(body)
	if has_session() and path != "/health":
		headers.append("Authorization: Bearer %s" % session_token)
	var error := request.request(
		"%s:%d%s" % [LOOPBACK_URL, _api_port, path],
		headers,
		HTTPClient.METHOD_GET if method == "GET" else HTTPClient.METHOD_POST,
		request_body
	)
	if error != OK:
		request.queue_free()
		call_deferred("_complete_immediate_failure", request_id, error)

func _complete_immediate_failure(request_id: int, error: int) -> void:
	_set_connection_status("disconnected")
	request_completed.emit(
		request_id,
		false,
		0,
		{},
		"Could not start the local HTTP request (%d)." % error
	)
	_finish_mutation_request(request_id)

func _on_http_completed(
	result: int,
	response_code: int,
	_response_headers: PackedStringArray,
	response_body: PackedByteArray,
	request_id: int,
	method: String,
	path: String,
	body: Dictionary,
	safe_read: bool,
	attempt: int,
	request: HTTPRequest
) -> void:
	request.queue_free()
	var network_failed := result != HTTPRequest.RESULT_SUCCESS
	var server_failed := response_code >= 500
	if safe_read and attempt < MAX_SAFE_READ_RETRIES and (network_failed or server_failed):
		_request(method, path, body, safe_read, request_id, attempt + 1)
		return

	var parsed: Variant = JSON.parse_string(response_body.get_string_from_utf8())
	var envelope: Dictionary = parsed if parsed is Dictionary else {}
	var succeeded := (
		not network_failed
		and response_code >= 200
		and response_code < 300
		and parsed is Dictionary
	)
	var payload: Dictionary
	var message := ""
	if succeeded:
		var data: Variant = envelope.get("data", {})
		if data is Dictionary:
			payload = data
			if path == "/api/v1/simulation/reset":
				_command_sequence = 0
				var token: Variant = payload.get("session_token", "")
				if token is String:
					session_token = token
		else:
			succeeded = false
			message = "The local API response did not contain a JSON object."
		if not succeeded:
			message = "The local API response did not contain a JSON object."
	else:
		var error_value: Variant = envelope.get("error", {})
		if error_value is Dictionary:
			payload = error_value
			message = str(error_value.get("message", "Local API request failed."))
		elif not parsed is Dictionary:
			message = "The local API response was not valid JSON."
		else:
			message = "Local API connection failed (HTTP %d, result %d)." % [response_code, result]

	if network_failed:
		_set_connection_status("disconnected")
	elif response_code > 0:
		_set_connection_status("connected")
	request_completed.emit(request_id, succeeded, response_code, payload, message)
	_finish_mutation_request(request_id)

func _finish_mutation_request(request_id: int) -> void:
	if request_id != _active_mutation_request_id:
		return
	_active_mutation_request_id = -1
	if not _queued_mutations.is_empty():
		_start_http_request(_queued_mutations.pop_front())

func _set_connection_status(status: String) -> void:
	if connection_status == status:
		return
	connection_status = status
	connection_status_changed.emit(status)
