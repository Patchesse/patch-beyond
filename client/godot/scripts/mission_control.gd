extends Node2D

const TRAINING = preload("res://scripts/training_director.gd")
const NOTEBOOK = preload("res://scripts/operations_notebook.gd")
const DOOR = preload("res://scripts/facility_door.gd")
const MISSION_VALIDATOR = preload("res://scripts/mission_definition_validator.gd")
var training := TRAINING.new()
var notebook: OperationsNotebook

@onready var _input_manager: PatchBeyondInputManager = get_node("/root/InputManager") as PatchBeyondInputManager
@onready var _api_client: PatchBeyondApiClient = get_node("/root/ApiClient") as PatchBeyondApiClient
@onready var player: PatchessePlayer = $Player
@onready var hud: MissionControlHud = $UI/MissionHUD
@onready var terminal: VirtualCommandTerminal = $UI/CommandTerminal
@onready var dashboard: SimulatedTelemetryDashboard = $UI/TelemetryDashboard
@onready var game_menu: MissionGameMenu = $UI/GameMenu
@onready var advance_timer: Timer = $AdvanceTimer
@onready var refresh_timer: Timer = $RefreshTimer

var _request_context: Dictionary = {}
var _request_session: Dictionary = {}
var _busy_requests: Dictionary = {}
var _simulation_running := false
var _advance_in_flight := false
var _queued_real_seconds := 0.0
var _telemetry_fetch_for_command := ""
var _help_opened_by_shortcut := false
var _pending_command_type := ""
var _active_session_id := ""
var _mission_start_pending := false
var _notebook_return_context: Dictionary = {}
var _restart_tutorial_after_reset := false
var _mission_definition_valid := false
var _mission_validation_errors := PackedStringArray()


func _ready() -> void:
	notebook = NOTEBOOK.new()
	notebook.name = "OperationsNotebook"
	$UI.add_child(notebook)
	notebook.setup(self)
	notebook.close_requested.connect(_close_notebook)
	add_child(training)
	training.setup(self)
	_validate_mission_definition()
	player.interaction_requested.connect(_on_station_interaction)
	player.nearby_station_changed.connect(_on_nearby_station_changed)
	_input_manager.bindings_changed.connect(_refresh_nearby_interaction_hint)
	hud.connect_requested.connect(_connect_to_api)
	hud.pause_requested.connect(_pause_simulation)
	hud.resume_requested.connect(_resume_simulation)
	hud.step_requested.connect(_step_next_event)
	hud.speed_requested.connect(_change_time_scale)
	hud.telemetry_requested.connect(_request_telemetry_access)
	hud.terminal_requested.connect(_request_terminal_access)
	hud.mission_requested.connect(_open_mission_info)
	hud.menu_requested.connect(func() -> void: game_menu.open_view("menu"))
	hud.help_requested.connect(func() -> void: game_menu.open_view("help"))
	hud.mission_help_requested.connect(_open_mission_help)
	hud.notebook_requested.connect(_open_notebook)
	hud.restart_requested.connect(_request_mission_restart)
	hud.simulation_details_visibility_changed.connect(func(_is_open: bool) -> void: training._update_tutorial_view())
	terminal.command_submitted.connect(_submit_command)
	terminal.close_requested.connect(_close_station_panel)
	terminal.next_event_requested.connect(_step_next_event)
	terminal.clock_action_requested.connect(func(action: String, factor: float) -> void:
		match action:
			"pause": _pause_simulation()
			"resume": _resume_simulation()
			"scale": _change_time_scale(factor)
	)
	dashboard.close_requested.connect(_close_station_panel)
	dashboard.telemetry_request_requested.connect(_request_telemetry_command)
	game_menu.action_requested.connect(_on_menu_action)
	game_menu.menu_visibility_changed.connect(_on_menu_visibility_changed)
	_api_client.request_completed.connect(_on_api_request_completed)
	_api_client.connection_status_changed.connect(_on_connection_status_changed)
	advance_timer.timeout.connect(_on_advance_timer_timeout)
	refresh_timer.timeout.connect(_on_refresh_timer_timeout)
	hud.set_connection_status(_api_client.connection_status)
	hud.set_session_available(_api_client.has_session() and _api_client.connection_status == "connected")
	if _api_client.has_session():
		_request_state("state")
	game_menu.open_launch_menu()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if not _input_manager.event_is_action_pressed(event, "open_menu"):
		return
	if hud.is_simulation_details_open():
		hud.close_simulation_details()
		get_viewport().set_input_as_handled()
		return
	if _input_manager.consume_escape_capture_suppression():
		get_viewport().set_input_as_handled()
		return
	if terminal.visible or dashboard.visible or training.workstation.visible or notebook.visible:
		if notebook.visible:
			_close_notebook()
		else:
			_close_station_panel()
	elif game_menu.is_reset_confirmation_open():
		game_menu.close_reset_confirmation()
	elif game_menu.is_menu_open():
		game_menu.close_menu()
	else:
		game_menu.open_view("menu")
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _simulation_running:
		_queued_real_seconds += delta
	else:
		_queued_real_seconds = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	# Function-key navigation remains available from stations, menus, the tutorial,
	# and the notebook. Character and simulation controls stay blocked while typing.
	if _input_manager.event_is_action_pressed(event, "open_help"):
		if game_menu.is_menu_open() and game_menu.current_view == "help":
			game_menu.close_menu()
			hud.set_controls_guide_visible(true)
			_help_opened_by_shortcut = false
		else:
			_help_opened_by_shortcut = true
			hud.set_controls_guide_visible(false)
			game_menu.open_view("help")
		get_viewport().set_input_as_handled()
		return
	if _input_manager.event_is_action_pressed(event, "open_mission"):
		_open_mission_info()
		get_viewport().set_input_as_handled()
		return
	if _input_manager.event_is_action_pressed(event, "open_telemetry"):
		_request_telemetry_access()
		get_viewport().set_input_as_handled()
		return
	if _input_manager.event_is_action_pressed(event, "open_terminal"):
		_request_terminal_access()
		get_viewport().set_input_as_handled()
		return
	if _input_manager.event_is_action_pressed(event, "open_notebook"):
		if notebook.visible:
			_close_notebook()
		else:
			_open_notebook()
		get_viewport().set_input_as_handled()
		return
	if _input_manager.is_text_entry_focused():
		return
	if _input_manager.event_is_action_pressed(event, "toggle_simulation_pause"):
		_toggle_simulation_pause()
		get_viewport().set_input_as_handled()
		return
	if terminal.visible or dashboard.visible or training.workstation.visible or notebook.visible:
		return
	if game_menu.is_menu_open():
		return


func _connect_to_api() -> void:
	if "health" in _request_context.values() or "reset" in _request_context.values():
		return
	hud.set_connection_status("connecting")
	hud.show_message(tr("UI_API_CONNECTING"))
	_track(_api_client.health_check(), "health")


func start_mission_from_mcc() -> void:
	if not player.is_station_in_range(get_node("MissionDesk")):
		hud.show_message("Mission start, resume and results review are available at MCC-01. Return to Mission Control first.")
		return
	if not _mission_definition_valid:
		hud.show_error("Mission start is blocked because its guidance definition failed validation: %s" % "; ".join(_mission_validation_errors))
		return
	if _mission_start_pending:
		hud.show_message("Mission start is already waiting for the Python simulator.")
		return
	if training.guide.mission_status == "active":
		_close_station_panel()
		hud.show_message("Mission resumed. Current progress is preserved.")
		training.tutorial_event("mission_resumed")
		return
	if training.guide.mission_status == "completed":
		_close_station_panel()
		game_menu.open_mission_complete(training.guide.summary())
		return
	_mission_start_pending = true
	if not _api_client.has_session() or _api_client.connection_status != "connected":
		_connect_to_api()
		return
	if training.guide.session_id.is_empty():
		_request_state("state")
		return
	_maybe_start_pending_mission()


func _maybe_start_pending_mission() -> void:
	if not _mission_start_pending:
		return
	if not _api_client.has_session() or _api_client.connection_status != "connected":
		return
	if training.guide.mission_status == "active":
		_mission_start_pending = false
		_close_station_panel()
		return
	if training.guide.session_id.is_empty():
		return
	if not training.guide.start_mission():
		_mission_start_pending = false
		hud.show_error("Mission could not start because the Python session is not ready.")
		return
	_mission_start_pending = false
	get_node("CommunicationsDoor").set_locked(false)
	_close_station_panel()
	hud.show_message("Mission started · 1/%d objectives" % training.guide.required_total())
	training.tutorial_event("mission_started")


func _pause_simulation() -> void:
	if not _require_connected_session():
		return
	_track(_api_client.pause_simulation(), "pause")


func _resume_simulation() -> void:
	if not _require_connected_session():
		return
	_track(_api_client.resume_simulation(), "resume")


func _toggle_simulation_pause() -> void:
	if not _require_connected_session():
		return
	if _simulation_running:
		_pause_simulation()
	else:
		_resume_simulation()


func _step_next_event() -> void:
	if not _require_connected_session():
		return
	_track(_api_client.advance_to_next_event(), "step")


func _change_time_scale(factor: float) -> void:
	if not _require_connected_session():
		return
	_track(_api_client.set_time_scale(factor), "time_scale")


func _submit_command(command_type: String, parameters: Dictionary) -> void:
	if not player.is_station_in_range(get_node("ComputerStation")):
		terminal.set_submission_pending(false)
		hud.show_message("Commands can be transmitted only at COM-01. Follow the route to Communications.")
		return
	if not _require_connected_session():
		terminal.show_feedback(tr("UI_CONNECT_REQUIRED"))
		return
	terminal.set_submission_pending(true)
	_pending_command_type = command_type
	var request := _api_client.submit_command(command_type, parameters)
	var context := "command"
	if training.tutorial_active:
		context = "tutorial_command"
	elif training.com_active:
		context = "guided_command"
	_track(request, context)


func _request_telemetry_command() -> void:
	if not player.is_station_in_range(get_node("ComputerStation")):
		hud.show_message("To request a new packet, go to COM-01 and use the command terminal.")
		return
	if not _require_connected_session():
		dashboard.set_status("lost")
		return
	dashboard.set_status("waiting")
	_submit_command("request_telemetry", {})


func _on_station_interaction(station: Node) -> void:
	if not station is Node2D or not player.is_station_in_range(station):
		return
	if not training.use(station):
		hud.show_message(tr("UI_STATION_MISSING"))


func _on_nearby_station_changed(station: Node2D) -> void:
	training.nearby(station)
	if not bool(player.get("_controls_enabled")) or game_menu.is_menu_open() or terminal.visible or dashboard.visible or training.workstation.visible or notebook.visible:
		hud.set_interaction_hint()
		return
	if station is DOOR:
		hud.set_interaction_hint(
			"[%s] %s" % [_input_manager.get_binding_text("interact"), station.prompt()],
			station.get_global_transform_with_canvas().origin
		)
		return
	if station == null or not station is MissionStation:
		hud.set_interaction_hint()
		return
	var prompt_key := "PROMPT_MISSION"
	match (station as MissionStation).station_id:
		"terminal":
			prompt_key = "PROMPT_TERMINAL"
		"telemetry":
			prompt_key = "PROMPT_TELEMETRY"
		"reception":
			prompt_key = "TRAINING_PROMPT_BRIEFING"
		"navigation":
			prompt_key = "TRAINING_PROMPT_NAVIGATION"
		"engineering":
			prompt_key = "TRAINING_PROMPT_ENGINEERING"
		"control":
			prompt_key = "TRAINING_PROMPT_CONTROL"
		_:
			hud.set_interaction_hint(
				"[%s] Use %s" % [_input_manager.get_binding_text("interact"), tr(station.title_key)],
				station.get_global_transform_with_canvas().origin
			)
			return
	hud.set_interaction_hint(
		"[%s] %s" % [_input_manager.get_binding_text("interact"), tr(prompt_key)],
		station.get_global_transform_with_canvas().origin
	)


func _refresh_nearby_interaction_hint() -> void:
	_on_nearby_station_changed(player.get_nearest_station())


func _open_terminal() -> void:
	if not player.is_station_in_range(get_node("ComputerStation")):
		hud.show_message("Go to COM-01 and use the station before opening its command terminal.")
		return
	training.clear_panels()
	game_menu.close_menu()
	dashboard.visible = false
	terminal.visible = true
	training._update_tutorial_view()
	player.set_controls_enabled(false)
	hud.set_interaction_hint()
	terminal.focus_entry()
	if _api_client.has_session():
		_track(_api_client.read_state(), "state")
		_track(_api_client.read_command_catalog(), "command_catalog")
	else:
		terminal.show_feedback(tr("UI_CONNECT_REQUIRED"))


func _request_terminal_access() -> void:
	var mission_active := training.guide.mission_status == "active"
	var event := training.guide.current_event()
	var com_station := get_node("ComputerStation") as Node2D
	var at_com := player.is_station_in_range(com_station)
	if not at_com:
		hud.show_message("Go to COM-01 by following the route, then use the station to open its command terminal.")
		return
	if mission_active and event == "com_near" and not training.com_active:
		hud.show_message("COM-01 is in range. Press %s to open the Communications station before using F4." % _input_manager.get_binding_text("interact"))
		return
	var preserve_com_access := training.com_active or at_com
	_open_terminal()
	if preserve_com_access:
		training.com_active = true
		training._update_com()


func _request_telemetry_access() -> void:
	var telemetry_station := get_node("TelemetryStation") as Node2D
	var at_telemetry := player.is_station_in_range(telemetry_station)
	if training.guide.mission_status == "active":
		var event := training.guide.current_event()
		if event == "response":
			hud.show_message("Stay at COM-01. Select Next Event until Python reports the response; then follow the route to TLM-01.")
			return
		if event in ["telemetry", "interpret"]:
			if not at_telemetry:
				hud.show_message("Go to TLM-01 and press %s. The delivered packet is inspected there." % _input_manager.get_binding_text("interact"))
				return
	if not training._telemetry_received and not at_telemetry:
		hud.show_message("No telemetry packet is available yet. Go to TLM-01 to inspect it after Python returns a response.")
		return
	_open_dashboard()


func _open_mission_help() -> void:
	game_menu.open_mission_help(training.current_guided_action().help)


func _request_mission_restart() -> void:
	game_menu.request_reset_confirmation()


func _open_dashboard() -> void:
	var station_inspection_required := training.guide.mission_status == "active" and training.guide.current_event() in ["telemetry", "interpret"]
	var telemetry_station := get_node("TelemetryStation") as Node2D
	var at_telemetry := player.is_station_in_range(telemetry_station)
	if station_inspection_required and not at_telemetry:
		hud.show_message("Telemetry inspection is available at TLM-01. Return to the station first.")
		return
	if not training._telemetry_received and not at_telemetry:
		hud.show_message("No telemetry packet is available yet. Go to TLM-01 after Python reports a response.")
		return
	training.clear_panels()
	game_menu.close_menu()
	terminal.visible = false
	dashboard.visible = true
	training._update_tutorial_view()
	player.set_controls_enabled(false)
	hud.set_interaction_hint()
	training.telemetry_active = true
	training.tutorial_event("telemetry_opened")
	var at_com := player.is_station_in_range(get_node("ComputerStation"))
	var can_request := _api_client.has_session() and at_com
	var request_hint := "Connect the local simulator first."
	if _api_client.has_session() and not at_com:
		request_hint = "Go to COM-01 to transmit a new telemetry request."
	dashboard.set_request_enabled(can_request, request_hint)
	dashboard.set_status("waiting" if _api_client.has_session() else "lost")
	if _api_client.has_session():
		_track(_api_client.read_telemetry(), "telemetry")


func _open_mission_info() -> void:
	game_menu.open_view("mission")


func _open_notebook() -> void:
	if notebook.visible:
		return
	_notebook_return_context = {
		"menu_open": game_menu.is_menu_open(),
		"menu_view": game_menu.current_view,
		"terminal": terminal.visible,
		"dashboard": dashboard.visible,
		"workstation": training.workstation.visible,
		"desk": training._current_desk,
		"com_active": training.com_active,
		"tutorial": training.tutorial_active,
	}
	training.clear_panels()
	terminal.hide()
	dashboard.hide()
	game_menu.close_menu()
	notebook.show()
	training._update_tutorial_view()
	player.set_controls_enabled(false)
	hud.set_interaction_hint()
	training.tutorial_event("notebook_opened")


func _close_notebook() -> void:
	if not notebook.visible:
		return
	notebook.hide()
	training.tutorial_event("notebook_closed")
	var context := _notebook_return_context.duplicate(true)
	_notebook_return_context.clear()
	if bool(context.get("terminal", false)):
		_open_terminal()
		training.com_active = bool(context.get("com_active", false))
		training._update_com()
	elif bool(context.get("dashboard", false)):
		_open_dashboard()
	elif bool(context.get("workstation", false)):
		training._open_desk(str(context.get("desk", "control")))
	if bool(context.get("menu_open", false)):
		game_menu.open_view(str(context.get("menu_view", "menu")))
	if training.tutorial_active:
		training._update_tutorial_view()
	var tutorial_welcome: bool = training._tutorial_mode in ["welcome", "complete", "lesson_review_complete"]
	var another_interface := game_menu.is_menu_open() or terminal.visible or dashboard.visible or training.workstation.visible
	player.set_controls_enabled(not another_interface and not tutorial_welcome and not training.tutorial_active)
	_refresh_nearby_interaction_hint()
	if terminal.visible:
		terminal.focus_entry()
	elif not another_interface:
		get_viewport().gui_release_focus()
		hud.restore_focus()


func _close_station_panel() -> void:
	var was_open := terminal.visible or dashboard.visible or training.workstation.visible
	training.clear_panels()
	terminal.visible = false
	dashboard.visible = false
	var tutorial_welcome := training._tutorial_mode in ["welcome", "complete", "lesson_review_complete"]
	player.set_controls_enabled(not game_menu.is_menu_open() and not tutorial_welcome)
	_refresh_nearby_interaction_hint()
	_refresh_nearby_interaction_hint()
	get_viewport().gui_release_focus()
	hud.restore_focus()
	if was_open:
		training.tutorial_event("computer_closed")


func _on_menu_visibility_changed(is_open: bool) -> void:
	var return_to_game := not is_open and not terminal.visible and not dashboard.visible and not training.workstation.visible and not notebook.visible
	var tutorial_welcome := training._tutorial_mode in ["welcome", "complete", "lesson_review_complete"]
	player.set_controls_enabled(return_to_game and not tutorial_welcome)
	if return_to_game:
		_refresh_nearby_interaction_hint()
	if return_to_game:
		hud.restore_focus()
	if not is_open and _help_opened_by_shortcut:
		hud.set_controls_guide_visible(true)
		_help_opened_by_shortcut = false


func _on_menu_action(action: String) -> void:
	if action.begins_with("tutorial_lesson:"):
		game_menu.close_menu()
		training.open_tutorial_lesson(action.get_slice(":", 1).to_int())
		return
	match action:
		"resume":
			game_menu.close_menu()
			if training._tutorial_mode == "welcome":
				training._on_tutorial_exit()
		"notebook":
			_open_notebook()
		"start_training_mission":
			game_menu.close_menu()
			if training._tutorial_mode == "welcome":
				training._on_tutorial_exit()
			if player.is_station_in_range(get_node("MissionDesk")):
				training._open_desk("control")
			else:
				hud.show_message("Go to MCC-01 in Mission Control and press %s to open the briefing. The mission starts only when you select Start Mission." % _input_manager.get_binding_text("interact"))
		"restart_tutorial":
			game_menu.close_menu()
			training.restart_tutorial()
		"restart_training":
			game_menu.close_menu()
			training.restart_tutorial()
		"start_over":
			game_menu.close_menu()
			training.restart_tutorial()
			if _api_client.has_session() and _api_client.connection_status == "connected":
				_restart_tutorial_after_reset = true
				_track(_api_client.reset_simulation(), "reset")
			else:
				hud.show_error("Tutorial progress restarted. The Python session could not be reset while the simulator is offline.")
		"terminal":
			_open_terminal()
		"telemetry":
			_open_dashboard()
		"reset_simulation":
			if _require_connected_session():
				_track(_api_client.reset_simulation(), "reset")
		"tutorial":
			game_menu.close_menu()
			training.start_tutorial()
		"review_results":
			game_menu.close_menu()
			training.open_results()
		"quit":
			get_tree().quit()


func _on_advance_timer_timeout() -> void:
	if not _api_client.has_session() or not _simulation_running:
		_queued_real_seconds = 0.0
		return
	if _advance_in_flight:
		return
	if _queued_real_seconds >= advance_timer.wait_time:
		_send_advance(_queued_real_seconds)


func _send_advance(real_seconds: float) -> void:
	_queued_real_seconds = 0.0
	_advance_in_flight = true
	_track(_api_client.advance_simulation(real_seconds), "advance")


func _on_refresh_timer_timeout() -> void:
	if _api_client.has_session() and _api_client.connection_status == "connected":
		_request_state("state")


func _request_state(context: String) -> void:
	if _api_client.has_session():
		_track(_api_client.read_state(), context)


func _track(request_id: int, context: String) -> void:
	_request_context[request_id] = context
	if context == "training_events":
		_request_session[request_id] = _active_session_id
	if context in ["health", "reset", "pause", "resume", "step", "time_scale", "advance"]:
		_busy_requests[request_id] = true
		hud.set_operation_pending(true)


func _on_api_request_completed(
	request_id: int,
	succeeded: bool,
	_response_code: int,
	payload: Dictionary,
	error_message: String
) -> void:
	var context := str(_request_context.get(request_id, ""))
	_request_context.erase(request_id)
	var request_session := str(_request_session.get(request_id, ""))
	_request_session.erase(request_id)
	if context == "training_events" and request_session != _active_session_id:
		return
	if _busy_requests.has(request_id):
		_busy_requests.erase(request_id)
		hud.set_operation_pending(not _busy_requests.is_empty())
	if context == "advance":
		_advance_in_flight = false
	if context in ["command", "guided_command", "tutorial_command"]:
		terminal.set_submission_pending(false)
	if not succeeded:
		_simulation_running = false
		_queued_real_seconds = 0.0
		hud.show_error(error_message)
		if context == "health":
			hud.set_connection_status(_api_client.connection_status)
			_mission_start_pending = false
		if context == "reset":
			_mission_start_pending = false
			_restart_tutorial_after_reset = false
		if context in ["command", "guided_command", "tutorial_command"]:
			terminal.show_feedback(error_message)
			if context == "guided_command":
				training.guide.status = error_message
				training.guide.changed.emit()
			if context == "tutorial_command":
				training.tutorial_error(error_message)
			if _pending_command_type == "request_telemetry":
				dashboard.set_status("lost" if _api_client.connection_status == "disconnected" else "invalid")
			_pending_command_type = ""
		if context == "telemetry":
			dashboard.set_status("lost" if _api_client.connection_status == "disconnected" else "invalid")
		if context == "advance":
			_queued_real_seconds = 0.0
		return

	match context:
		"health":
			var session_initialized := bool(payload.get("session_initialized", false))
			if _api_client.has_session():
				if session_initialized:
					_request_state("state")
				else:
					_mission_start_pending = false
					hud.show_error(tr("UI_API_NO_SESSION"))
			elif session_initialized:
				_mission_start_pending = false
				hud.show_error(tr("UI_API_ACTIVE_SESSION"))
			else:
				_track(_api_client.reset_simulation(), "reset")
		"reset":
			_active_session_id = str(payload.get("session_id", ""))
			terminal.begin_session()
			dashboard.clear_telemetry()
			_telemetry_fetch_for_command = ""
			hud.set_session_available(_api_client.has_session() and _api_client.connection_status == "connected")
			game_menu.set_session_available(_api_client.has_session() and _api_client.connection_status == "connected")
			hud.set_current_command({})
			hud.show_message(tr("UI_CONNECTED_SESSION"))
			var state: Dictionary = payload.get("state", {})
			_apply_state(state)
			player.global_position = Vector2(214.0, 470.0)
			player.velocity = Vector2.ZERO
			player.set_controls_enabled(true)
			_close_station_panel()
			if game_menu.is_menu_open():
				game_menu.close_menu()
			if _restart_tutorial_after_reset:
				_restart_tutorial_after_reset = false
				training.restart_tutorial()
			hud.show_message("Training reset. Go to MCC-01 and select Start Mission when you are ready.")
			_track(_api_client.read_command_catalog(), "command_catalog")
		"state", "time_scale":
			_apply_state(payload)
		"pause":
			_apply_state(payload)
			if payload.get("simulation", {}).get("status") == "paused":
				training.tutorial_event("clock_paused")
		"resume":
			_apply_state(payload)
			if payload.get("simulation", {}).get("status") == "running":
				training.tutorial_event("clock_resumed")
		"step":
			var state: Dictionary = payload.get("state", {})
			_apply_state(state)
			if payload.get("event") != null:
				training.tutorial_event("clock_next_event")
			else:
				hud.show_message(tr("UI_NO_PENDING_EVENTS"))
		"advance":
			var state: Dictionary = payload.get("state", {})
			_apply_state(state)
			if context == "advance" and _queued_real_seconds > 0.0 and _simulation_running:
				_send_advance(_queued_real_seconds)
		"command", "guided_command", "tutorial_command":
			var command: Dictionary = payload.get("command", {})
			if context == "guided_command":
				training.guide.accept_command(command)
				_request_state("state")
			elif context == "tutorial_command":
				training.tutorial_command_accepted(command)
				_request_state("state")
			terminal.update_commands([command])
			hud.set_current_command(command)
			_pending_command_type = ""
			if context == "command":
				_request_state("state")
		"command_catalog":
			var commands: Array = payload.get("commands", [])
			terminal.set_command_catalog(commands)
			_validate_mission_definition(commands, true)
		"telemetry":
			if not _active_session_id.is_empty() and payload.get("session_id") != _active_session_id:
				return
			if not dashboard.update_telemetry(payload, training._state):
				hud.show_error(tr("UI_TELEMETRY_INVALID"))
			else:
				training.telemetry_loaded(payload)
		"training_events":
			training.record_events(payload.get("items", []))


func _validate_mission_definition(command_catalog: Array = [], command_catalog_loaded := false) -> void:
	_mission_validation_errors = MISSION_VALIDATOR.validate(
		training.guide.definition,
		self,
		command_catalog,
		true,
		command_catalog_loaded
	)
	_mission_definition_valid = _mission_validation_errors.is_empty()
	if not _mission_definition_valid:
		hud.show_error("Mission guidance validation failed: %s" % "; ".join(_mission_validation_errors))


func _apply_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	if not _active_session_id.is_empty() and state.get("session_id") != _active_session_id:
		return
	training.apply_state(state)
	_maybe_start_pending_mission()
	_simulation_running = str(state.get("simulation", {}).get("status", "paused")) == "running"
	if not _simulation_running:
		_queued_real_seconds = 0.0
	hud.set_session_available(_api_client.has_session() and _api_client.connection_status == "connected")
	hud.update_state(state)
	terminal.update_commands(state.get("commands", []))
	game_menu.set_mission_state(state)
	var simulation: Dictionary = state.get("simulation", {})
	dashboard.set_simulation_time(float(simulation.get("current_time_s", 0.0)))
	var commands: Array = state.get("commands", [])
	if not commands.is_empty() and commands.back() is Dictionary:
		var command: Dictionary = commands.back()
		hud.set_current_command(command)
		var command_id := str(command.get("command_id", ""))
		if (
			str(command.get("command_type", "")) == "request_telemetry"
			and str(command.get("status", "")) == "completed"
			and command_id != _telemetry_fetch_for_command
		):
			_telemetry_fetch_for_command = command_id
			if dashboard.visible:
				dashboard.set_status("waiting")
			_track(_api_client.read_telemetry(), "telemetry")


func _require_connected_session() -> bool:
	if _api_client.has_session() and _api_client.connection_status == "connected":
		return true
	hud.show_message(tr("UI_CONNECT_REQUIRED"))
	return false


func _on_connection_status_changed(status: String) -> void:
	training.note_connection(status == "connected")
	hud.set_connection_status(status)
	hud.set_session_available(_api_client.has_session() and status == "connected")
	game_menu.set_session_available(_api_client.has_session() and status == "connected")
	dashboard.set_request_enabled(_api_client.has_session() and status == "connected")
	if status == "disconnected" and dashboard.visible and not _request_context.is_empty():
		dashboard.set_status("lost")
