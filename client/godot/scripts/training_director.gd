extends Node

const GUIDE = preload("res://scripts/guided_mission.gd")
const DESK = preload("res://scripts/training_workstation.gd")
const DOOR = preload("res://scripts/facility_door.gd")
const TUTORIAL_PREFERENCES_PATH := "user://tutorial.cfg"
const OBJECTIVE_TARGETS := {
	"mission_start": "MissionDesk", "approach_door": "CommunicationsDoor",
	"door_open": "CommunicationsDoor", "com_near": "ComputerStation", "com_open": "ComputerStation",
	"link_read": "ComputerStation", "command": "ComputerStation", "departure": "ComputerStation",
	"arrival": "ComputerStation", "processing": "ComputerStation", "response": "ComputerStation",
	"telemetry": "TelemetryStation", "interpret": "TelemetryStation", "review": "MissionDesk", "complete": "MissionDesk",
}
const OBJECTIVE_ROUTE_POINTS := {
	"MissionDesk": Vector2(214, 460),
	"CommunicationsDoor": Vector2(480, 568),
	"ComputerStation": Vector2(480, 366),
	"TelemetryStation": Vector2(858, 129),
}
const TUTORIAL_LESSONS := [
	{"id": "movement", "title": "Tutorial 01 · Movement"},
	{"id": "mission_start", "title": "Tutorial 02 · Start the mission"},
	{"id": "sprint", "title": "Tutorial 03 · Sprint"},
	{"id": "crouch", "title": "Tutorial 04 · Crouch"},
	{"id": "jump", "title": "Tutorial 05 · Jump"},
	{"id": "door", "title": "Tutorial 06 · Interaction"},
	{"id": "computer", "title": "Tutorial 07 · Computer operation"},
	{"id": "command", "title": "Tutorial 08 · Virtual commands"},
	{"id": "clock", "title": "Tutorial 09 · Simulation controls"},
	{"id": "telemetry", "title": "Tutorial 10 · Telemetry"},
	{"id": "notebook", "title": "Tutorial 11 · Operations Notebook"},
	{"id": "restart", "title": "Tutorial 12 · Restart safely"},
]

var guide := GUIDE.new()
var workstation: PanelContainer
var com_active := false
var telemetry_active := false
var _mission: Node2D
var _state: Dictionary = {}
var _events: Array = []
var _current_desk := ""
var _marker: Label
var _interpretation := ""
var _route_refresh_remaining := 0.0
var _telemetry_received := false
var _shield: ColorRect
var tutorial_active := false
var tutorial_index := -1
var tutorial_completed_ids: Array[String] = []
var _tutorial_panel: PanelContainer
var _tutorial_title: Label
var _tutorial_text: Label
var _tutorial_progress: Label
var _tutorial_primary: Button
var _tutorial_exit: Button
var _tutorial_mode := ""
var _tutorial_lesson_complete := false
var _tutorial_first_launch := false
var _tutorial_review_mode := false
var _tutorial_authorized_current_session := false
var _tutorial_door_opened := false
var _tutorial_door_start_side := 0.0
var _tutorial_last_position := Vector2.ZERO
var _tutorial_movement_distance := 0.0
var _tutorial_action_evidence: Array[String] = []
var _tutorial_clock_evidence: Array[String] = []
var _tutorial_command_id := ""
var _tutorial_packet: Dictionary = {}
var _tutorial_response_received := false
var _tutorial_telemetry_available := false
var _tutorial_telemetry_opened := false
var _tutorial_preferences := ConfigFile.new()

func setup(mission: Node2D) -> void:
	_mission = mission
	_shield = ColorRect.new()
	_shield.color = Color(0.01, 0.025, 0.045, 0.75)
	_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shield.hide()
	_mission.get_node("UI").add_child(_shield)
	workstation = DESK.new()
	workstation.hide()
	_mission.get_node("UI").add_child(workstation)
	workstation.anchor_left = 0.17
	workstation.anchor_right = 0.78
	workstation.anchor_top = 0.17
	workstation.anchor_bottom = 0.82
	workstation.closed.connect(_mission._close_station_panel)
	workstation.action_selected.connect(_desk_action)
	_mission.game_menu.menu_visibility_changed.connect(_on_menu_visibility_changed)
	_mission.game_menu.restart_confirmation_requested.connect(_on_restart_confirmation_requested)
	_mission.game_menu.restart_confirmation_cancelled.connect(_on_restart_confirmation_cancelled)
	_marker = Label.new()
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.add_theme_color_override("font_color", Color("eac16c"))
	_marker.add_theme_color_override("font_shadow_color", Color("16212d"))
	_marker.add_theme_constant_override("shadow_offset_y", 2)
	_mission.add_child(_marker)
	_mission.player.action_performed.connect(_on_tutorial_player_action)
	for name in ["CommunicationsDoor", "TelemetryDoor", "NavigationDoor", "EngineeringDoor"]:
		var door = _mission.get_node(name)
		door.state_changed.connect(_door_changed.bind(door))
	guide.changed.connect(_render)
	_mission.hud.guidance_changed.connect(_set_assistance)
	_mission.terminal.acknowledge_link.connect(func() -> void:
		if com_active and not _state.get("link", {}).is_empty():
			guide.record("link_read")
	)
	_mission.dashboard.interpretation_selected.connect(_interpret)
	_mission.get_node("CommunicationsDoor").set_locked(true)
	_render()
	_build_tutorial_panel()
	_check_first_launch()


func _process(delta: float) -> void:
	_route_refresh_remaining -= delta
	if _route_refresh_remaining <= 0.0:
		_route_refresh_remaining = 0.2
		_update_objective_route()
	if not tutorial_active or tutorial_index < 0 or tutorial_index >= TUTORIAL_LESSONS.size():
		return
	var lesson_id := str(TUTORIAL_LESSONS[tutorial_index]["id"])
	if lesson_id == "movement":
		_tutorial_movement_distance += _mission.player.global_position.distance_to(_tutorial_last_position)
		if _tutorial_movement_distance >= 8.0:
			_tutorial_complete_lesson()
	if lesson_id == "door" and _tutorial_door_opened:
		var door := _mission.get_node("CommunicationsDoor") as Node2D
		var player_position: Vector2 = _mission.player.global_position
		var side := signf(_tutorial_door_start_side)
		if absf(player_position.x - door.global_position.x) <= 42.0 and (player_position.y - door.global_position.y) * side < -18.0:
			_tutorial_complete_lesson()
	_tutorial_last_position = _mission.player.global_position

func note_connection(connected: bool) -> void:
	if guide.connected != connected:
		guide.connected = connected
		_render()
	if tutorial_active:
		_update_tutorial_view()

func apply_state(state: Dictionary) -> void:
	_state = state
	note_connection(_mission._api_client.connection_status == "connected")
	var new_session := str(state.get("session_id", ""))
	if not new_session.is_empty() and new_session != guide.session_id:
		var replacing := not guide.session_id.is_empty()
		_telemetry_received = false
		_interpretation = ""
		_events = []
		guide.reset_session(new_session)
		_mission.get_node("CommunicationsDoor").set_locked(true)
		if replacing:
			_mission._close_station_panel()
	if tutorial_active:
		_observe_tutorial_command(state)
	else:
		guide.ingest_state(state)
	_update_com()
	if workstation.visible:
		workstation.update_body(_desk_body(_current_desk))
		workstation.update_details(_desk_details(_current_desk))
		workstation.update_state(_state if guide.connected else {}, _state.get("link", {}) if guide.connected else {}, guide.connected)

func record_events(items: Array) -> void:
	_events = items
	if workstation.visible and _current_desk == "control":
		workstation.update_body(_desk_body("control"))

func nearby(station: Node2D) -> void:
	if not tutorial_active and station == _mission.get_node("CommunicationsDoor"):
		guide.record("approach_door")
		if station.state == DOOR.State.OPEN:
			guide.record("door_open")
	if not tutorial_active and station == _mission.get_node("ComputerStation"):
		if _mission.get_node("CommunicationsDoor").state == DOOR.State.OPEN:
			guide.record("door_open")
		guide.record("com_near")

func use(station: Node2D) -> bool:
	if station is DOOR:
		station.interact()
		return true
	if not station is MissionStation:
		return false
	match station.station_id:
		"terminal":
			_mission._open_terminal()
			com_active = true
			if tutorial_active:
				tutorial_event("computer_opened", "terminal")
			else:
				guide.record("com_open")
			_update_com()
		"telemetry":
			_mission._open_dashboard()
			telemetry_active = true
			tutorial_event("telemetry_opened")
		"reception", "control", "navigation", "engineering":
			if station.station_id == "navigation" and not tutorial_active:
				guide.record("navigation_open")
			_open_desk(station.station_id)
		_:
			return false
	return true

func clear_panels() -> void:
	com_active = false
	telemetry_active = false
	workstation.hide()
	_shield.hide()
	_mission.dashboard.show_interpretation(false)
	_update_com()

func telemetry_loaded(payload: Dictionary) -> void:
	if not telemetry_active:
		return
	if tutorial_active:
		if _tutorial_response_received and not _tutorial_packet.is_empty() and payload.get("packets", []).has(_tutorial_packet):
			_tutorial_telemetry_available = true
			_maybe_complete_tutorial_telemetry()
		return
	var result: Dictionary = guide.command_record.get("result", {})
	var packet: Dictionary = result.get("data", {}).get("telemetry", {})
	if packet.is_empty() or not payload.get("packets", []).has(packet):
		return
	for measurement: Dictionary in packet.get("measurements", []):
		if measurement.get("name") != "spacecraft.operational_status":
			continue
		_interpretation = str(measurement.get("value", ""))
		_telemetry_received = not _interpretation.is_empty()
		if _telemetry_received and not tutorial_active:
			guide.record("telemetry")
		break

func _interpret(value: String) -> void:
	if tutorial_active or not telemetry_active or not _telemetry_received or guide.current_event() != "interpret":
		return
	if value == _interpretation:
		guide.record("interpret")
		_mission.dashboard.set_interpretation_feedback("Correct. The delivered packet reports %s." % value)
	else:
		_mission.dashboard.set_interpretation_feedback("Check the status value and provenance in the delivered packet, then try again.")

func _door_changed(door: Node2D) -> void:
	if door == _mission.get_node("CommunicationsDoor") and door.state == DOOR.State.OPEN:
		if tutorial_active:
			tutorial_event("door_open")
		else:
			guide.record("door_open")
	_mission._on_nearby_station_changed(_mission.player.get_nearest_station())

func _open_desk(id: String) -> void:
	_mission._close_station_panel()
	_mission.game_menu.close_menu()
	_current_desk = id
	var titles := {
		"reception": "REC-01 · Reception",
		"control": "MCC-01 · Mission Control",
		"navigation": "NAV-01 · Navigation overview",
		"engineering": "ENG-01 · Engineering diagnostics",
	}
	var action := ""
	var caption := ""
	var mission_start_lesson := tutorial_active and tutorial_index >= 0 and str(TUTORIAL_LESSONS[tutorial_index]["id"]) == "mission_start"
	if (not tutorial_active or mission_start_lesson) and id == "control" and guide.mission_status in ["not_started", "available"]:
		action = "start_mission"
		caption = "Start Mission"
	elif (not tutorial_active or mission_start_lesson) and id == "control" and guide.mission_status == "active" and guide.current_event() in ["review", "complete"]:
		if guide.current_event() == "review":
			guide.record("review")
		if guide.current_event() == "complete":
			action = "complete"
			caption = "Acknowledge results"
	elif (not tutorial_active or mission_start_lesson) and id == "control" and guide.mission_status == "active":
		action = "resume_mission"
		caption = "Resume Mission"
	workstation.present_station(
		titles[id], _desk_body(id), _desk_details(id), id, _state if guide.connected else {},
		_state.get("link", {}) if guide.connected else {}, guide.connected, action, caption
	)
	_shield.show()
	_mission.player.set_controls_enabled(false)
	_mission.hud.set_interaction_hint()
	if id == "control" and guide.connected and not guide.session_id.is_empty():
		_mission._track(_mission._api_client.read_events(), "training_events")

func _desk_action(action: String) -> void:
	var mission_start_lesson := tutorial_active and tutorial_index >= 0 and str(TUTORIAL_LESSONS[tutorial_index]["id"]) == "mission_start"
	if tutorial_active and not mission_start_lesson:
		return
	if action in ["start_mission", "resume_mission"]:
		_mission.start_mission_from_mcc()
		return
	if guide.record(action):
		if guide.mission_status == "completed":
			_mission._close_station_panel()
			_mission.game_menu.open_mission_complete(guide.summary())
			return
		var title := "REC-01 · Briefing acknowledged" if action == "briefing" else "MCC-01 · Results ready"
		workstation.present(title, _desk_body(_current_desk))

func _desk_body(id: String) -> String:
	var link: Dictionary = _state.get("link", {}) if guide.connected else {}
	var craft: Dictionary = _state.get("spacecraft", {}) if guide.connected else {}
	if id == "reception":
		return "%s\n\n%s\n\n%s" % [guide.definition["title"], guide.definition["description"], guide.definition["context"]]
	if id == "control" and guide.mission_status in ["not_started", "available"]:
		var connection := "Python session ready." if guide.connected and not guide.session_id.is_empty() else "Python connects when you select Start Mission."
		return "%s\n\nEstablish a modeled link with the fictional training probe and review its simulated telemetry.\n\n%s" % [
			guide.definition["title"], connection,
		]
	if id == "navigation":
		if link.is_empty():
			return "Connect the local simulator to read the training baseline."
		return "Training link is available. The schematic is illustrative and not to scale."
	if id == "engineering":
		var latest_diagnostic := "No diagnostic response received yet."
		for command: Dictionary in _state.get("commands", []).slice(-8):
			if command.get("response_time_s") != null:
				latest_diagnostic = "%s · %s" % [command.get("command_type", "Command"), command.get("response", "Response received")]
		return "Operational state: %s\nLatest diagnostic: %s" % [craft.get("operational_status", "Unavailable"), latest_diagnostic]
	if guide.command_record.has("response_time_s"):
		var round_trip := float(guide.command_record["response_time_s"]) - float(guide.command_record["submission_time_s"])
		return "Round trip: %.3f s\nSpacecraft condition: %s" % [round_trip, _interpretation if not _interpretation.is_empty() else craft.get("operational_status", "Unavailable")]
	return "Current objective: %s\nMission progress: %d/%d" % [
		guide.summary().get("current_objective", "Mission complete"), guide.required_completed(), guide.required_total(),
	]


func _desk_details(id: String) -> String:
	var link: Dictionary = _state.get("link", {}) if guide.connected else {}
	var craft: Dictionary = _state.get("spacecraft", {}) if guide.connected else {}
	if id == "reception":
		return "%s\n\n%s" % [guide.definition.get("context", ""), guide.definition.get("primary", "")]
	if id == "navigation":
		if link.is_empty():
			return "No modeled position or link values are available while disconnected."
		return "Target: %s\nPython-configured distance: %.3f km\nCalculated one-way light time: %.3f s\nConfigured processing delay: %.3f s\nCalculated round trip: %.3f s\nData source: local Python simulation configuration and communications model.\nReference frame, position, velocity, and orbital trajectory are not modeled." % [link["target"], link["distance_km"], link["one_way_s"], link["processing_s"], link["round_trip_s"]]
	if id == "engineering":
		var lines := PackedStringArray(["Latest operational state · %s" % craft.get("operational_status", "Unavailable"), "Diagnostics are limited to commands currently supported by the Python model.", "CCS, FDS, AACS, power, thermal, and science instruments are not modeled."])
		return "\n\n".join(lines)
	if id == "control":
		var lines := PackedStringArray([guide.details()])
		for command: Dictionary in guide.completed_commands:
			lines.append("%s · sent %.3f s · response %.3f s\n%s" % [command.get("command_type", "Command"), float(command.get("submission_time_s", 0.0)), float(command.get("response_time_s", 0.0)), command.get("response", "")])
		if not guide.recoveries.is_empty():
			lines.append("Rejected requests · " + "; ".join(PackedStringArray(guide.recoveries)))
		if guide.connected and not _events.is_empty():
			var recent := PackedStringArray()
			for item: Dictionary in _events.slice(maxi(0, _events.size() - 6)):
				recent.append("%s · %.3f s" % [item.get("event_type", "Event"), float(item.get("scheduled_time_s", 0.0))])
			lines.append("Recent Python events\n" + "\n".join(recent))
		return "\n\n".join(lines)
	return ""

func _set_assistance(level: int) -> void:
	guide.assistance = level
	_render()


func mission_description() -> String:
	var inputs := _mission.get_node("/root/InputManager") as PatchBeyondInputManager
	return guide.description(_state, inputs.get_binding_text("interact"))


func mission_contextual_help() -> String:
	var inputs := _mission.get_node("/root/InputManager") as PatchBeyondInputManager
	return guide.contextual_help(_state, inputs.get_binding_text("interact"))


func open_results() -> void:
	_open_desk("control")

func _render() -> void:
	var mission_summary := guide.summary()
	_mission.hud.set_mission_progress(mission_summary, mission_description())
	_mission.game_menu.set_mission_summary(mission_summary, guide.details())
	_update_com()
	_mission.dashboard.show_interpretation(telemetry_active and guide.current_event() == "interpret")
	var event := guide.current_event()
	var panel_open: bool = _mission.terminal.visible or _mission.dashboard.visible or workstation.visible or _mission.notebook.visible or _mission.game_menu.is_menu_open()
	_marker.visible = not tutorial_active and not panel_open and guide.assistance < 2 and OBJECTIVE_TARGETS.has(event)
	if _marker.visible:
		var target := _mission.get_node(OBJECTIVE_TARGETS[event]) as Node2D
		_marker.position = target.position + Vector2(-36, -100)
		_marker.text = "◆ " + str(mission_summary.get("current_station", ""))
	_update_objective_route()


func _update_objective_route() -> void:
	var layout := _mission.get_node("FacilityLayout")
	var event := guide.current_event()
	if tutorial_active:
		var mission_start_lesson := tutorial_index >= 0 and str(TUTORIAL_LESSONS[tutorial_index]["id"]) == "mission_start"
		if not mission_start_lesson:
			layout.clear_navigation_route()
			return
		event = "mission_start"
	var panel_open: bool = _mission.terminal.visible or _mission.dashboard.visible or workstation.visible or _mission.notebook.visible or _mission.game_menu.is_menu_open()
	if guide.assistance >= 2 or panel_open or not OBJECTIVE_TARGETS.has(event):
		layout.clear_navigation_route()
		return
	var target_name := str(OBJECTIVE_TARGETS[event])
	var target_position: Vector2 = OBJECTIVE_ROUTE_POINTS.get(target_name, (_mission.get_node(target_name) as Node2D).global_position)
	if target_name.ends_with("Door"):
		var door := _mission.get_node(target_name) as Node2D
		var side := signf(_mission.player.global_position.y - door.global_position.y)
		if is_zero_approx(side):
			side = -1.0
		target_position = door.global_position + Vector2(0.0, 30.0 * side)
	layout.set_navigation_route(_mission.player.global_position, target_position)

func _update_com() -> void:
	var instruction := tutorial_instruction() if tutorial_active else mission_description()
	_mission.terminal.update_training(_state if guide.connected else {}, instruction, com_active)


func _build_tutorial_panel() -> void:
	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.name = "InteractiveTutorial"
	_tutorial_panel.anchor_left = 0.025
	_tutorial_panel.anchor_right = 0.025
	_tutorial_panel.anchor_top = 0.12
	_tutorial_panel.anchor_bottom = 0.42
	_tutorial_panel.visible = false
	_tutorial_panel.z_index = 20
	_tutorial_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_mission.get_node("UI").add_child(_tutorial_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	_tutorial_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	_tutorial_title = Label.new()
	_tutorial_title.add_theme_font_size_override("font_size", 18)
	_tutorial_title.add_theme_color_override("font_color", Color("62dceb"))
	column.add_child(_tutorial_title)
	_tutorial_progress = Label.new()
	_tutorial_progress.add_theme_font_size_override("font_size", 12)
	_tutorial_progress.add_theme_color_override("font_color", Color("94a3b8"))
	column.add_child(_tutorial_progress)
	_tutorial_text = Label.new()
	_tutorial_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_tutorial_text)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	column.add_child(buttons)
	_tutorial_primary = Button.new()
	_tutorial_primary.custom_minimum_size.y = 36
	_tutorial_primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tutorial_primary.pressed.connect(_on_tutorial_primary)
	buttons.add_child(_tutorial_primary)
	_tutorial_exit = Button.new()
	_tutorial_exit.custom_minimum_size.y = 36
	_tutorial_exit.pressed.connect(_on_tutorial_exit)
	buttons.add_child(_tutorial_exit)
	get_viewport().size_changed.connect(_layout_tutorial_panel)
	_layout_tutorial_panel()


func _layout_tutorial_panel() -> void:
	if not is_instance_valid(_tutorial_panel):
		return
	var viewport: Vector2 = _mission.get_viewport().get_visible_rect().size
	var width := clampf(viewport.x * 0.34, 320.0, 500.0)
	_tutorial_panel.custom_minimum_size = Vector2(width, 0.0)
	_tutorial_panel.offset_right = width


func _check_first_launch() -> void:
	var path := _tutorial_preferences_path()
	var result := _tutorial_preferences.load(path)
	if result == OK:
		var saved_ids: Variant = _tutorial_preferences.get_value("tutorial", "completed_ids", [])
		if saved_ids is Array:
			for saved_id in saved_ids:
				var lesson_id := str(saved_id)
				for lesson: Dictionary in TUTORIAL_LESSONS:
					if lesson_id == str(lesson["id"]) and lesson_id not in tutorial_completed_ids:
						tutorial_completed_ids.append(lesson_id)
	var seen := result == OK and bool(_tutorial_preferences.get_value("tutorial", "first_prompt_seen", false))
	if seen:
		return
	_tutorial_first_launch = true
	_tutorial_mode = "welcome"
	_tutorial_panel.show()
	_mission.player.set_controls_enabled(false)
	_update_tutorial_view()


func _tutorial_preferences_path() -> String:
	var configured_path := OS.get_environment("PATCH_BEYOND_TUTORIAL_PATH")
	return configured_path if not configured_path.is_empty() else TUTORIAL_PREFERENCES_PATH


func _save_tutorial_preferences() -> void:
	_tutorial_preferences.set_value("tutorial", "completed_ids", tutorial_completed_ids.duplicate())
	_tutorial_preferences.save(_tutorial_preferences_path())


func open_tutorial() -> void:
	if tutorial_active:
		_tutorial_panel.show()
		_update_tutorial_view()
		return
	_tutorial_first_launch = false
	_tutorial_mode = "welcome"
	_tutorial_panel.show()
	_mission.player.set_controls_enabled(false)
	_update_tutorial_view()


func start_tutorial() -> void:
	_start_tutorial()


func restart_tutorial() -> void:
	tutorial_active = false
	tutorial_index = -1
	tutorial_completed_ids.clear()
	_tutorial_command_id = ""
	_tutorial_packet.clear()
	_tutorial_response_received = false
	_tutorial_telemetry_available = false
	_tutorial_telemetry_opened = false
	_tutorial_preferences.set_value("tutorial", "completed_ids", [])
	_tutorial_preferences.set_value("tutorial", "completed", false)
	_tutorial_preferences.set_value("tutorial", "first_prompt_seen", true)
	_save_tutorial_preferences()
	open_tutorial()


func open_tutorial_lesson(index: int) -> void:
	if index < 0 or index >= TUTORIAL_LESSONS.size():
		return
	tutorial_active = true
	tutorial_index = index
	_tutorial_review_mode = true
	_tutorial_first_launch = false
	_tutorial_mode = "lesson"
	_start_tutorial_lesson()


func tutorial_progress() -> Dictionary:
	return {
		"completed_ids": tutorial_completed_ids.duplicate(),
		"completed": tutorial_completed_ids.size(),
		"total": TUTORIAL_LESSONS.size(),
		"active": tutorial_active,
		"current_index": tutorial_index,
	}


func _start_tutorial() -> void:
	tutorial_active = true
	tutorial_index = 0
	_tutorial_review_mode = false
	_tutorial_first_launch = false
	_tutorial_command_id = ""
	_tutorial_packet.clear()
	_tutorial_response_received = false
	_tutorial_telemetry_available = false
	_tutorial_telemetry_opened = false
	_tutorial_mode = "lesson"
	_tutorial_preferences.set_value("tutorial", "first_prompt_seen", true)
	_tutorial_preferences.set_value("tutorial", "completed", false)
	_save_tutorial_preferences()
	_start_tutorial_lesson()


func _start_tutorial_lesson() -> void:
	_tutorial_lesson_complete = false
	_tutorial_action_evidence.clear()
	_tutorial_clock_evidence.clear()
	_tutorial_door_opened = false
	_tutorial_last_position = _mission.player.global_position
	_tutorial_movement_distance = 0.0
	var lesson_id := str(TUTORIAL_LESSONS[tutorial_index]["id"])
	if lesson_id == "door":
		var door := _mission.get_node("CommunicationsDoor") as Node2D
		_tutorial_door_start_side = signf(_mission.player.global_position.y - door.global_position.y)
		if is_zero_approx(_tutorial_door_start_side):
			_tutorial_door_start_side = 1.0
		var door_node = _mission.get_node("CommunicationsDoor")
		door_node.set_locked(false)
	if lesson_id == "command":
		_tutorial_authorized_current_session = false
	if lesson_id == "telemetry":
		_tutorial_telemetry_opened = false
		_tutorial_telemetry_available = _tutorial_response_received and not _tutorial_packet.is_empty()
	_mission.player.set_controls_enabled(true)
	_update_tutorial_view()


func _on_tutorial_primary() -> void:
	match _tutorial_mode:
		"welcome":
			_start_tutorial()
		"lesson_complete":
			_advance_tutorial()
		"confirm_session":
			_tutorial_authorized_current_session = true
			_tutorial_mode = "lesson"
			_update_tutorial_view()
		"connect":
			_mission._connect_to_api()
			_tutorial_mode = "lesson"
			_update_tutorial_view()
		"complete":
			_on_tutorial_exit()
		"lesson_review_complete":
			_on_tutorial_exit()


func _on_tutorial_exit() -> void:
	if _tutorial_mode == "welcome" and _tutorial_first_launch:
		_tutorial_preferences.set_value("tutorial", "first_prompt_seen", true)
		_tutorial_preferences.set_value("tutorial", "skipped", true)
		_save_tutorial_preferences()
	tutorial_active = false
	_tutorial_mode = ""
	_tutorial_panel.hide()
	_mission.player.set_controls_enabled(not _mission.game_menu.is_menu_open() and not _mission.terminal.visible and not _mission.dashboard.visible and not workstation.visible)
	_update_com()


func _advance_tutorial() -> void:
	if _tutorial_review_mode:
		tutorial_active = false
		_tutorial_mode = "lesson_review_complete"
		_mission.player.set_controls_enabled(true)
		_update_tutorial_view()
		return
	if tutorial_index + 1 < TUTORIAL_LESSONS.size():
		tutorial_index += 1
		_tutorial_mode = "lesson"
		_start_tutorial_lesson()
		return
	tutorial_active = false
	_tutorial_mode = "complete"
	_tutorial_preferences.set_value("tutorial", "first_prompt_seen", true)
	_tutorial_preferences.set_value("tutorial", "completed", true)
	_save_tutorial_preferences()
	_mission.player.set_controls_enabled(true)
	_update_tutorial_view()
	_update_com()


func _update_tutorial_view() -> void:
	if not is_instance_valid(_tutorial_panel):
		return
	var has_open_interface: bool = _mission.game_menu.is_menu_open() or _mission.terminal.visible or _mission.dashboard.visible or workstation.visible or _mission.notebook.visible
	if has_open_interface:
		_tutorial_panel.hide()
	else:
		_tutorial_panel.visible = not _tutorial_mode.is_empty()
	if _tutorial_mode == "welcome":
		_tutorial_title.text = "WELCOME TO PATCH BEYOND"
		_tutorial_progress.text = "Optional interactive tutorial · %d short lessons" % TUTORIAL_LESSONS.size()
		_tutorial_text.text = "Learn to explore the facility and operate a simulated space mission. You can skip now and replay the tutorial from Help at any time."
		_tutorial_primary.text = "Start Tutorial"
		_tutorial_primary.disabled = false
		_tutorial_exit.text = "Skip Tutorial" if _tutorial_first_launch else "Back to Game"
		return
	if _tutorial_mode == "complete":
		_tutorial_title.text = "Tutorial complete"
		_tutorial_progress.text = "%d/%d lessons completed" % [TUTORIAL_LESSONS.size(), TUTORIAL_LESSONS.size()]
		_tutorial_text.text = "You are ready to begin your mission. Your mission progress was tracked separately."
		_tutorial_primary.text = "Return to Game"
		_tutorial_primary.disabled = false
		_tutorial_exit.text = "Close"
		return
	if _tutorial_mode == "lesson_review_complete":
		_tutorial_title.text = "Lesson complete"
		_tutorial_progress.text = "Lesson review · Mission progress unchanged"
		_tutorial_text.text = "You may repeat another lesson from Help or return to the game."
		_tutorial_primary.text = "Return to Help"
		_tutorial_primary.disabled = false
		_tutorial_exit.text = "Back to Game"
		return
	if tutorial_index < 0 or tutorial_index >= TUTORIAL_LESSONS.size():
		return
	var lesson: Dictionary = TUTORIAL_LESSONS[tutorial_index]
	var lesson_id := str(lesson["id"])
	_tutorial_title.text = str(lesson["title"])
	var completed_count := tutorial_completed_ids.size()
	if _tutorial_lesson_complete and lesson_id not in tutorial_completed_ids:
		completed_count += 1
	_tutorial_progress.text = "Tutorial · %d/%d lessons completed" % [completed_count, TUTORIAL_LESSONS.size()]
	_tutorial_exit.text = "Return to Game"
	_tutorial_primary.disabled = not _tutorial_lesson_complete and _tutorial_mode not in ["connect", "confirm_session"]
	if _tutorial_lesson_complete:
		_tutorial_mode = "lesson_complete"
		_tutorial_text.text = "Lesson complete. Continue when you are ready."
		_tutorial_primary.text = "Continue"
		_tutorial_primary.disabled = false
		return
	if lesson_id == "command":
		if not _mission._api_client.has_session() or _mission._api_client.connection_status != "connected":
			_tutorial_mode = "connect"
			_tutorial_text.text = "This lesson needs the local Python simulator. Connect to it; an active session will not be reset automatically."
			_tutorial_primary.text = "Connect to simulator"
			_tutorial_primary.disabled = false
		elif not _tutorial_authorized_current_session:
			_tutorial_mode = "confirm_session"
			_tutorial_text.text = "This lesson sends request_telemetry in the current virtual session. It will not reset the session, but it adds a real simulated command and response. Continue?"
			_tutorial_primary.text = "Use current session"
			_tutorial_primary.disabled = false
		else:
			_tutorial_mode = "lesson"
			_tutorial_text.text = tutorial_instruction()
			_tutorial_primary.text = "Waiting for Python"
			_tutorial_primary.disabled = true
	else:
		_tutorial_mode = "lesson"
		_tutorial_text.text = tutorial_instruction()
		_tutorial_primary.text = "Waiting for action"
		_tutorial_primary.disabled = true


func tutorial_instruction() -> String:
	if tutorial_index < 0 or tutorial_index >= TUTORIAL_LESSONS.size():
		return ""
	var lesson_id := str(TUTORIAL_LESSONS[tutorial_index]["id"])
	var inputs := _mission.get_node("/root/InputManager") as PatchBeyondInputManager
	match lesson_id:
		"movement":
			return "Use %s / %s / %s / %s to walk. Patchesse must actually move." % [inputs.get_binding_text("move_up"), inputs.get_binding_text("move_left"), inputs.get_binding_text("move_down"), inputs.get_binding_text("move_right")]
		"mission_start":
			return "At MCC-01 · Mission Control, press %s and select Start Mission (or Resume Mission for an active session). The mission begins only after that explicit action." % inputs.get_binding_text("interact")
		"sprint":
			return "Hold %s while moving to run." % inputs.get_binding_text("sprint")
		"crouch":
			return "Hold %s to crouch. The character must enter the crouch state." % inputs.get_binding_text("crouch")
		"jump":
			return "Press %s to jump. The jump animation must begin." % inputs.get_binding_text("jump")
		"door":
			return "Approach the highlighted COM access door and press %s. Then walk through the open doorway." % inputs.get_binding_text("interact")
		"computer":
			return "Approach COM-01 and press %s. Close the workstation to finish the lesson." % inputs.get_binding_text("interact")
		"command":
			return "At COM-01, enter request_telemetry and select Send or press Enter. Inserting it does not send the command."
		"clock":
			match _tutorial_clock_evidence.size():
				0:
					if str(_state.get("simulation", {}).get("status", "paused")) == "paused":
						return "The virtual clock starts paused. Select Resume to start it, then Pause. Patchesse can move either way."
					return "Expand Simulation data and controls, then select Pause. %s also toggles the Python clock; Patchesse can still move." % inputs.get_binding_text("toggle_simulation_pause")
				1:
					return "Python confirmed Pause. Now select Resume and wait for the running status."
				_:
					if not _tutorial_command_id.is_empty() and not _tutorial_response_received:
						return "Python confirmed Resume. Select Next Event one event at a time until the telemetry response is complete."
					return "Python confirmed Resume. Select Next Event once to advance one pending virtual event."
		"telemetry":
			return "After Python confirms the response, open Telemetry with %s or use TLM-01. Inspect the delivered status and provenance." % inputs.get_binding_text("open_telemetry")
		"notebook":
			return "Open Operations Notebook with %s or click Notebook in the bottom bar/menu. Close it to return here; your mission session stays unchanged." % inputs.get_binding_text("open_notebook")
		"restart":
			return "Select Restart in the bottom bar or menu, read the Restart Mission confirmation, then choose Cancel to keep your active mission and Python session."
	return "Follow the highlighted action."


func _on_tutorial_player_action(action: String) -> void:
	if not tutorial_active or tutorial_index < 0 or tutorial_index >= TUTORIAL_LESSONS.size():
		return
	var lesson_id := str(TUTORIAL_LESSONS[tutorial_index]["id"])
	if action == lesson_id:
		_tutorial_complete_lesson()


func tutorial_event(event: String, detail := "") -> void:
	if not tutorial_active or tutorial_index < 0 or tutorial_index >= TUTORIAL_LESSONS.size():
		return
	var lesson_id := str(TUTORIAL_LESSONS[tutorial_index]["id"])
	if lesson_id == "door" and event == "door_open":
		_tutorial_door_opened = true
	elif lesson_id == "computer":
		if event == "computer_opened" and detail == "terminal":
			_tutorial_action_evidence.append("opened")
		elif event == "computer_closed" and "opened" in _tutorial_action_evidence:
			_tutorial_complete_lesson()
	elif lesson_id == "clock" and event in ["clock_paused", "clock_resumed", "clock_next_event"]:
		var expected_order := ["clock_paused", "clock_resumed", "clock_next_event"]
		if _tutorial_clock_evidence.size() < expected_order.size() and event == expected_order[_tutorial_clock_evidence.size()]:
			_tutorial_clock_evidence.append(event)
		_maybe_complete_tutorial_clock()
	elif lesson_id == "telemetry" and event == "telemetry_opened":
		_tutorial_telemetry_opened = true
		_maybe_complete_tutorial_telemetry()
	elif lesson_id == "mission_start" and event in ["mission_started", "mission_resumed"]:
		_tutorial_complete_lesson()
	elif lesson_id == "notebook":
		if event == "notebook_opened":
			_tutorial_action_evidence.append("opened")
		elif event == "notebook_closed" and "opened" in _tutorial_action_evidence:
			_tutorial_complete_lesson()
	elif lesson_id == "restart":
		if event == "restart_confirmation_opened" and detail == "mission":
			_tutorial_action_evidence.append("confirmation_opened")
		elif event == "restart_confirmation_cancelled" and detail == "mission" and "confirmation_opened" in _tutorial_action_evidence:
			_tutorial_complete_lesson()
	_update_tutorial_view()


func _on_menu_visibility_changed(_is_open: bool) -> void:
	_update_tutorial_view()


func _on_restart_confirmation_requested(kind: String) -> void:
	tutorial_event("restart_confirmation_opened", kind)


func _on_restart_confirmation_cancelled(kind: String) -> void:
	tutorial_event("restart_confirmation_cancelled", kind)
	var restart_lesson_active := tutorial_active and tutorial_index >= 0 and str(TUTORIAL_LESSONS[tutorial_index]["id"]) == "restart"
	if kind == "mission" and restart_lesson_active and _tutorial_mode == "lesson_complete":
		_mission.game_menu.close_menu()


func tutorial_command_accepted(command: Dictionary) -> void:
	if not tutorial_active or tutorial_index < 0 or str(TUTORIAL_LESSONS[tutorial_index]["id"]) != "command":
		return
	if command.get("command_type") != "request_telemetry" or command.get("status") == "rejected":
		return
	var id := str(command.get("command_id", ""))
	if id.is_empty() or command.get("status") != "in_transit" or not command.has("scheduled_arrival_time_s"):
		return
	_tutorial_command_id = id
	_tutorial_complete_lesson()


func tutorial_error(message: String) -> void:
	_mission.hud.show_error(message)
	if is_instance_valid(_tutorial_text):
		_tutorial_text.text += "\n\n" + message


func _observe_tutorial_command(state: Dictionary) -> void:
	if _tutorial_command_id.is_empty():
		return
	for command: Dictionary in state.get("commands", []):
		if command.get("command_id") != _tutorial_command_id or command.get("status") != "completed":
			continue
		if command.get("response_time_s") == null:
			continue
		var result: Dictionary = command.get("result", {})
		var data: Dictionary = result.get("data", {})
		var packet: Dictionary = data.get("telemetry", {})
		if packet.is_empty():
			return
		_tutorial_packet = packet.duplicate(true)
		_tutorial_response_received = true
		_tutorial_telemetry_available = true
		_maybe_complete_tutorial_clock()
		_maybe_complete_tutorial_telemetry()
		return


func _maybe_complete_tutorial_clock() -> void:
	if not tutorial_active or tutorial_index < 0 or str(TUTORIAL_LESSONS[tutorial_index]["id"]) != "clock":
		return
	if _tutorial_clock_evidence.size() < 3:
		return
	if not _tutorial_command_id.is_empty() and not _tutorial_response_received:
		return
	_tutorial_complete_lesson()


func _maybe_complete_tutorial_telemetry() -> void:
	if tutorial_active and tutorial_index >= 0 and str(TUTORIAL_LESSONS[tutorial_index]["id"]) == "telemetry" and _tutorial_response_received and _tutorial_telemetry_available and _tutorial_telemetry_opened:
		_tutorial_complete_lesson()


func _tutorial_complete_lesson() -> void:
	if _tutorial_lesson_complete or tutorial_index < 0 or tutorial_index >= TUTORIAL_LESSONS.size():
		return
	_tutorial_lesson_complete = true
	var lesson_id := str(TUTORIAL_LESSONS[tutorial_index]["id"])
	if not _tutorial_review_mode and lesson_id not in tutorial_completed_ids:
		tutorial_completed_ids.append(lesson_id)
		_save_tutorial_preferences()
	_tutorial_mode = "lesson_complete"
	_update_tutorial_view()
	if is_instance_valid(_mission):
		_update_com()
