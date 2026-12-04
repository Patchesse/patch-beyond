extends Node

const GUIDE = preload("res://scripts/guided_mission.gd")
const DESK = preload("res://scripts/training_workstation.gd")
const DOOR = preload("res://scripts/facility_door.gd")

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
var _telemetry_received := false
var _shield: ColorRect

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
	_marker = Label.new()
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.add_theme_color_override("font_color", Color("eac16c"))
	_marker.add_theme_color_override("font_shadow_color", Color("16212d"))
	_marker.add_theme_constant_override("shadow_offset_y", 2)
	_mission.add_child(_marker)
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

func note_connection(connected: bool) -> void:
	if guide.connected != connected:
		guide.connected = connected
		_render()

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
		if replacing:
			_mission._close_station_panel()
	guide.ingest_state(state)
	_update_com()
	if workstation.visible and _current_desk != "reception":
		workstation.update_body(_desk_body(_current_desk))

func record_events(items: Array) -> void:
	_events = items
	if workstation.visible and _current_desk == "control":
		workstation.update_body(_desk_body("control"))

func nearby(station: Node2D) -> void:
	if station == _mission.get_node("CommunicationsDoor"):
		guide.record("approach_door")
		if station.state == DOOR.State.OPEN:
			guide.record("door_open")
	if station == _mission.get_node("ComputerStation"):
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
			guide.record("com_open")
			_update_com()
		"telemetry":
			_mission._open_dashboard()
			telemetry_active = true
		"reception", "control", "navigation", "engineering":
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

func telemetry_loaded(payload: Dictionary) -> void:
	if not telemetry_active:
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
		if _telemetry_received:
			guide.record("telemetry")
		break

func _interpret(value: String) -> void:
	if not telemetry_active or not _telemetry_received or guide.current().get("event") != "interpret":
		return
	if value == _interpretation:
		guide.record("interpret")
		_mission.dashboard.set_interpretation_feedback("Correct. The delivered packet reports %s." % value)
	else:
		_mission.dashboard.set_interpretation_feedback("Check the status value and provenance in the delivered packet, then try again.")

func _door_changed(door: Node2D) -> void:
	if door == _mission.get_node("CommunicationsDoor") and door.state == DOOR.State.OPEN:
		guide.record("door_open")
	_mission._on_nearby_station_changed(_mission.player.get_nearest_station())

func _open_desk(id: String) -> void:
	_mission._close_station_panel()
	_mission.game_menu.close_menu()
	_current_desk = id
	var titles := {
		"reception": "REC-01 · Mission briefing",
		"control": "MCC-01 · Mission Control",
		"navigation": "NAV-01 · Navigation overview",
		"engineering": "ENG-01 · Engineering diagnostics",
	}
	var action := ""
	var caption := ""
	if id == "reception" and guide.current().get("event") == "briefing":
		action = "briefing"
		caption = "Acknowledge briefing"
	elif id == "control" and guide.current().get("event") in ["review", "complete"]:
		guide.record("review")
		action = "complete"
		caption = "Acknowledge results"
	workstation.present(titles[id], _desk_body(id), action, caption)
	_shield.show()
	_mission.player.set_controls_enabled(false)
	if id == "control" and guide.connected and not guide.session_id.is_empty():
		_mission._track(_mission._api_client.read_events(), "training_events")

func _desk_action(action: String) -> void:
	if guide.record(action):
		if action == "briefing":
			_mission.get_node("CommunicationsDoor").set_locked(false)
		var title := "Training complete · Mission 00" if action == "complete" else "REC-01 · Briefing acknowledged"
		workstation.present(title, _desk_body(_current_desk))

func _desk_body(id: String) -> String:
	var link: Dictionary = _state.get("link", {}) if guide.connected else {}
	var craft: Dictionary = _state.get("spacecraft", {}) if guide.connected else {}
	if id == "reception":
		return "%s\n\n%s\n\n%s\n\n%s" % [guide.definition["title"], guide.definition["description"], guide.definition["context"], guide.definition["primary"]]
	if id == "navigation":
		if link.is_empty():
			return "Connect the local simulator to read the training baseline."
		return "Station: %s\nTarget: %s\nTraining baseline: %.3f km · Light time %.3f s\nVirtual epoch: %.3f s · Distance configured · Light time Calculated\nReference frame, position, velocity, trajectory and orbital parameters: Not modeled." % [
			link["ground_station"], link["target"], link["distance_km"], link["one_way_s"],
			float(_state.get("simulation", {}).get("current_time_s", 0.0)),
		]
	if id == "engineering":
		var diagnostic_lines := PackedStringArray([
			"Spacecraft status: %s" % craft.get("operational_status", "Unavailable"),
			"Supported tools at COM-01: get_state, request_telemetry, transition_state <state>",
			"CCS, FDS, AACS, power, thermal and science instruments: Not modeled.",
			"Recent diagnostic responses and state transitions",
		])
		for command: Dictionary in _state.get("commands", []).slice(-8):
			if command.get("response_time_s") != null:
				diagnostic_lines.append("%s · %s · %s" % [command["command_type"], command["status"], command["response"]])
		return "\n\n".join(diagnostic_lines)
	var lines := PackedStringArray([guide.description(), "Spacecraft status: %s" % craft.get("operational_status", "Unavailable")])
	if guide.command_record.has("response_time_s"):
		lines.append("Measured round trip: %.3f s\nDelivered status: %s" % [
			float(guide.command_record["response_time_s"]) - float(guide.command_record["submission_time_s"]), _interpretation,
		])
		lines.append("Science review: outbound propagation, spacecraft processing and return propagation all contribute to response time.")
	for command: Dictionary in guide.completed_commands:
		lines.append("%s · sent %.3f s · received %.3f s\n%s" % [
			command["command_type"], command["submission_time_s"], command["response_time_s"], command["response"],
		])
	if not guide.recoveries.is_empty():
		lines.append("Recovered errors: " + ", ".join(guide.recoveries))
	var steps: Array = guide.definition["steps"]
	lines.append("Briefing: " + str(guide.definition["description"]) + "\n" + str(guide.definition["context"]))
	for index in range(steps.size()):
		var step: Dictionary = steps[index]
		lines.append("%s %d. %s\n%s" % ["✓" if index < guide.index else "○", index + 1, step["objective"], step["action"]])
	if guide.connected and not _events.is_empty():
		lines.append("Recent processed events")
		for item: Dictionary in _events.slice(maxi(0, _events.size() - 6)):
			lines.append("%s · %.3f s" % [item.get("event_type", "Event"), float(item.get("scheduled_time_s", 0.0))])
	return "\n\n".join(lines)

func _set_assistance(level: int) -> void:
	guide.assistance = level
	_render()

func _render() -> void:
	_mission.hud.set_mission_guide(guide.definition["title"], guide.description())
	_update_com()
	_mission.dashboard.show_interpretation(telemetry_active and guide.current().get("event") == "interpret")
	var targets := {
		"session": "Reception", "briefing": "Reception", "approach_door": "CommunicationsDoor",
		"door_open": "CommunicationsDoor", "com_near": "ComputerStation", "com_open": "ComputerStation",
		"link_read": "ComputerStation", "command": "ComputerStation", "departure": "ComputerStation",
		"status_command": "ComputerStation", "status_response": "ComputerStation",
		"arrival": "ComputerStation", "processing": "ComputerStation", "response": "ComputerStation",
		"telemetry": "TelemetryStation", "interpret": "TelemetryStation", "review": "MissionDesk", "complete": "MissionDesk",
	}
	var event := str(guide.current().get("event", ""))
	_marker.visible = guide.assistance < 2 and targets.has(event)
	if _marker.visible:
		var target := _mission.get_node(targets[event]) as Node2D
		_marker.position = target.position + Vector2(-32, -36)
		_marker.text = "◆ " + str(guide.current()["station"])

func _update_com() -> void:
	var suggestion := str(guide.current().get("command", "")) if guide.assistance == 0 else ""
	_mission.terminal.update_training(_state if guide.connected else {}, guide.description(), com_active, suggestion)
