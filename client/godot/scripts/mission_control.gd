extends Node2D

@onready var player: PatchessePlayer = $Player
@onready var hud: MissionControlHud = $UI/MissionHUD
@onready var terminal: VirtualCommandTerminal = $UI/CommandTerminal
@onready var dashboard: SimulatedTelemetryDashboard = $UI/TelemetryDashboard
@onready var advance_timer: Timer = $AdvanceTimer
@onready var refresh_timer: Timer = $RefreshTimer

var _request_context: Dictionary = {}
var _simulation_running := false
var _advance_in_flight := false
var _queued_real_seconds := 0.0

func _ready() -> void:
	player.interaction_requested.connect(_on_station_interaction)
	player.nearby_station_changed.connect(_on_nearby_station_changed)
	hud.connect_requested.connect(_connect_to_api)
	hud.pause_requested.connect(_pause_simulation)
	hud.resume_requested.connect(_resume_simulation)
	hud.step_requested.connect(_step_next_event)
	hud.speed_requested.connect(_change_time_scale)
	terminal.command_submitted.connect(_submit_command)
	terminal.close_requested.connect(_close_station_panel)
	dashboard.close_requested.connect(_close_station_panel)
	ApiClient.request_completed.connect(_on_api_request_completed)
	ApiClient.connection_status_changed.connect(hud.set_connection_status)
	advance_timer.timeout.connect(_on_advance_timer_timeout)
	refresh_timer.timeout.connect(_on_refresh_timer_timeout)
	hud.set_connection_status(ApiClient.connection_status)
	if ApiClient.has_session():
		_request_state("state")

func _process(delta: float) -> void:
	if _simulation_running:
		_queued_real_seconds += delta
	else:
		_queued_real_seconds = 0.0

func _connect_to_api() -> void:
	hud.show_message(tr("UI_API_CONNECTING"))
	_track(ApiClient.health_check(), "health")

func _pause_simulation() -> void:
	if ApiClient.has_session():
		_track(ApiClient.pause_simulation(), "pause")

func _resume_simulation() -> void:
	if ApiClient.has_session():
		_track(ApiClient.resume_simulation(), "resume")

func _step_next_event() -> void:
	if ApiClient.has_session():
		_track(ApiClient.advance_to_next_event(), "step")

func _change_time_scale(factor: float) -> void:
	if ApiClient.has_session():
		_track(ApiClient.set_time_scale(factor), "time_scale")

func _submit_command(command_type: String, parameters: Dictionary) -> void:
	if not ApiClient.has_session():
		terminal.show_feedback(tr("UI_CONNECT_REQUIRED"))
		return
	_track(ApiClient.submit_command(command_type, parameters), "command")

func _on_station_interaction(station: Node) -> void:
	if not station is MissionStation:
		return
	var mission_station := station as MissionStation
	hud.set_interaction_hint(tr(mission_station.title_key))
	if mission_station.station_id == "terminal":
		terminal.visible = true
		dashboard.visible = false
		player.set_controls_enabled(false)
		terminal.focus_entry()
		_request_state("state")
	elif mission_station.station_id == "telemetry":
		dashboard.visible = true
		terminal.visible = false
		player.set_controls_enabled(false)
		if ApiClient.has_session():
			_track(ApiClient.read_telemetry(), "telemetry")
	else:
		hud.show_message(tr("UI_STATION_MISSING"))

func _on_nearby_station_changed(station: Node2D) -> void:
	if station == null:
		hud.set_interaction_hint()
	elif station is MissionStation:
		hud.set_interaction_hint(tr((station as MissionStation).title_key))

func _close_station_panel() -> void:
	terminal.visible = false
	dashboard.visible = false
	player.set_controls_enabled(true)

func _on_advance_timer_timeout() -> void:
	if not ApiClient.has_session() or not _simulation_running:
		_queued_real_seconds = 0.0
		return
	if _advance_in_flight:
		return
	if _queued_real_seconds >= advance_timer.wait_time:
		_send_advance(_queued_real_seconds)

func _send_advance(real_seconds: float) -> void:
	_queued_real_seconds = 0.0
	_advance_in_flight = true
	_track(ApiClient.advance_simulation(real_seconds), "advance")

func _on_refresh_timer_timeout() -> void:
	if ApiClient.has_session():
		_request_state("state")

func _request_state(context: String) -> void:
	if ApiClient.has_session():
		_track(ApiClient.read_state(), context)

func _track(request_id: int, context: String) -> void:
	_request_context[request_id] = context

func _on_api_request_completed(
	request_id: int,
	succeeded: bool,
	_response_code: int,
	payload: Dictionary,
	error_message: String
) -> void:
	var context := str(_request_context.get(request_id, ""))
	_request_context.erase(request_id)
	if context == "advance":
		_advance_in_flight = false
	if not succeeded:
		hud.show_message(error_message)
		if context == "command":
			terminal.show_feedback(error_message)
		if context == "advance":
			_queued_real_seconds = 0.0
			_request_state("state")
		return

	match context:
		"health":
			_track(ApiClient.reset_simulation(), "reset")
		"reset":
			var state: Dictionary = payload.get("state", {})
			terminal.begin_session()
			dashboard.clear_telemetry()
			_apply_state(state)
			hud.show_message(tr("UI_CONNECTED_SESSION"))
		"state", "pause", "resume", "time_scale":
			_apply_state(payload)
		"step":
			var state: Dictionary = payload.get("state", {})
			_apply_state(state)
			if payload.get("event") == null:
				hud.show_message(tr("UI_NO_PENDING_EVENTS"))
		"advance":
			var state: Dictionary = payload.get("state", {})
			_apply_state(state)
			if _queued_real_seconds > 0.0:
				_send_advance(_queued_real_seconds)
		"command":
			var command: Dictionary = payload.get("command", {})
			terminal.update_commands([command])
			_request_state("state")
		"telemetry":
			dashboard.update_telemetry(payload)

func _apply_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	var simulation: Dictionary = state.get("simulation", {})
	_simulation_running = str(simulation.get("status", "paused")) == "running"
	if not _simulation_running:
		_queued_real_seconds = 0.0
	hud.update_state(state)
	terminal.update_commands(state.get("commands", []))
