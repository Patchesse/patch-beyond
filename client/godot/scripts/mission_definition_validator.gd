extends RefCounted
class_name MissionDefinitionValidator

const DOOR = preload("res://scripts/facility_door.gd")
const TARGETS := {
	"MCC-01": {"node": "MissionDesk", "station_id": "control", "title": "MCC-01"},
	"COM access": {"node": "CommunicationsDoor", "station_id": "", "title": ""},
	"COM-01": {"node": "ComputerStation", "station_id": "terminal", "title": "COM-01"},
	"TLM-01": {"node": "TelemetryStation", "station_id": "telemetry", "title": "TLM-01"},
}
const TARGET_POINTS := {
	"MCC-01": Vector2(214, 460),
	"COM access": Vector2(480, 568),
	"COM-01": Vector2(480, 366),
	"TLM-01": Vector2(858, 129),
}
const OPERATION_IDS := [
	"mcc.start_mission",
	"facility.navigate",
	"facility.open_door",
	"station.interact",
	"communications.open",
	"communications.acknowledge_link",
	"communications.submit_command",
	"simulation.next_event",
	"telemetry.inspect_packet",
	"telemetry.select_status",
	"mcc.review_results",
	"mcc.acknowledge_results",
]
const OPERATION_TARGETS := {
	"mcc.start_mission": "MCC-01",
	"facility.navigate": "COM access",
	"facility.open_door": "COM access",
	"station.interact": "COM-01",
	"communications.open": "COM-01",
	"communications.acknowledge_link": "COM-01",
	"communications.submit_command": "COM-01",
	"simulation.next_event": "COM-01",
	"telemetry.inspect_packet": "TLM-01",
	"telemetry.select_status": "TLM-01",
	"mcc.review_results": "MCC-01",
	"mcc.acknowledge_results": "MCC-01",
}


static func validate(
	definition: Dictionary,
	mission_root: Node,
	command_catalog: Array = [],
	check_commands := false,
	command_catalog_loaded := false
) -> PackedStringArray:
	var errors := PackedStringArray()
	if str(definition.get("id", "")).strip_edges().is_empty():
		errors.append("Mission definition has no stable ID.")
	var objectives: Array = definition.get("required_objectives", [])
	if objectives.is_empty():
		errors.append("Mission definition has no required objectives.")
	var ids: Dictionary = {}
	for objective: Dictionary in objectives:
		var objective_id := str(objective.get("id", "")).strip_edges()
		if objective_id.is_empty() or ids.has(objective_id):
			errors.append("Required objective IDs must be non-empty and unique: %s." % objective_id)
		else:
			ids[objective_id] = true
		var events: Array = objective.get("events", [])
		if events.is_empty():
			errors.append("Objective %s has no completion events." % objective_id)
		var actions: Dictionary = objective.get("actions", {})
		var expected: Dictionary = objective.get("expected_by_event", {})
		var destinations: Dictionary = objective.get("station_by_event", {})
		var operations: Dictionary = objective.get("operation_ids_by_event", {})
		for event_value in events:
			var event := str(event_value)
			if str(actions.get(event, "")).strip_edges().is_empty():
				errors.append("Objective %s has no actionable instruction for %s." % [objective_id, event])
			if str(expected.get(event, "")).strip_edges().is_empty():
				errors.append("Objective %s has no expected result for %s." % [objective_id, event])
			var destination := str(destinations.get(event, ""))
			if not TARGETS.has(destination):
				errors.append("Objective %s points to an unknown destination for %s: %s." % [objective_id, event, destination])
			elif not _destination_exists(mission_root, destination):
				errors.append("Objective %s destination %s is missing or has a different identity." % [objective_id, destination])
			elif not _route_exists(mission_root, destination):
				errors.append("Objective %s destination %s has no walkable route from the mission spawn." % [objective_id, destination])
			var operation_id := str(operations.get(event, ""))
			if operation_id not in OPERATION_IDS:
				errors.append("Objective %s references an unsupported action for %s: %s." % [objective_id, event, operation_id])
			else:
				if destination != str(OPERATION_TARGETS.get(operation_id, "")):
					errors.append("Objective %s pairs %s with the wrong destination %s." % [objective_id, operation_id, destination])
				if not _operation_exists(mission_root, operation_id):
					errors.append("Objective %s action %s has no matching control or backend operation." % [objective_id, operation_id])
		for key in actions:
			if str(key) not in events:
				errors.append("Objective %s defines an instruction for unknown event %s." % [objective_id, key])
		for key in expected:
			if str(key) not in events:
				errors.append("Objective %s defines an expected result for unknown event %s." % [objective_id, key])
		for key in destinations:
			if str(key) not in events:
				errors.append("Objective %s defines a destination for unknown event %s." % [objective_id, key])
		for key in operations:
			if str(key) not in events:
				errors.append("Objective %s defines an action ID for unknown event %s." % [objective_id, key])
		var commands: Dictionary = objective.get("commands", {})
		for event_value in commands:
			var command_event := str(event_value)
			var command_name := str(commands[event_value])
			if command_event not in events:
				errors.append("Objective %s references a command outside its events." % objective_id)
			if str(operations.get(command_event, "")) != "communications.submit_command":
				errors.append("Objective %s command %s has no supported submission action." % [objective_id, command_name])
			if check_commands:
				var command_exists := _catalog_contains(command_catalog, command_name) if command_catalog_loaded else _python_source_contains(command_name)
				if not command_exists:
					errors.append("Objective %s references a command missing from Python's supported registry: %s." % [objective_id, command_name])
	return errors


static func _destination_exists(mission_root: Node, destination: String) -> bool:
	var target: Dictionary = TARGETS[destination]
	var node := mission_root.get_node_or_null(str(target["node"]))
	if node == null:
		return false
	if destination == "COM access":
		return node is DOOR and node.has_method("interact")
	if not node is MissionStation:
		return false
	return node.station_id == str(target["station_id"]) and str(node.title_key).contains(str(target["title"]))


static func _route_exists(mission_root: Node, destination: String) -> bool:
	var layout := mission_root.get_node_or_null("FacilityLayout")
	if layout == null or not layout.has_method("navigation_path"):
		return false
	var path: PackedVector2Array = layout.call("navigation_path", Vector2(214, 470), TARGET_POINTS[destination])
	return not path.is_empty()


static func _operation_exists(mission_root: Node, operation_id: String) -> bool:
	var player := mission_root.get_node_or_null("Player")
	var terminal := mission_root.get_node_or_null("UI/CommandTerminal")
	var dashboard := mission_root.get_node_or_null("UI/TelemetryDashboard")
	var training: Node = mission_root.get("training")
	var api_client := mission_root.get_node_or_null("/root/ApiClient")
	if player == null or terminal == null or dashboard == null or training == null or api_client == null:
		return false
	match operation_id:
		"mcc.start_mission":
			return mission_root.get_node_or_null("MissionDesk") != null and training.has_method("_desk_action") and mission_root.has_method("start_mission_from_mcc")
		"facility.navigate":
			var layout := mission_root.get_node_or_null("FacilityLayout")
			return mission_root.get_node_or_null("CommunicationsDoor") != null and layout != null and layout.has_method("navigation_path") and InputMap.has_action("move_up")
		"facility.open_door":
			return mission_root.get_node_or_null("CommunicationsDoor").has_method("interact") and InputMap.has_action("interact")
		"station.interact":
			return mission_root.get_node_or_null("ComputerStation") != null and player.has_method("is_station_in_range") and InputMap.has_action("interact")
		"communications.open":
			return mission_root.get_node_or_null("ComputerStation") != null and terminal.has_method("update_training")
		"communications.acknowledge_link":
			return terminal.has_signal("acknowledge_link") and terminal.find_child("AcknowledgeLinkButton", true, false) != null
		"communications.submit_command":
			return terminal.has_signal("command_submitted") and terminal.find_child("SendCommandButton", true, false) != null
		"simulation.next_event":
			return terminal.has_signal("next_event_requested") and terminal.find_child("TerminalNextEventButton", true, false) != null and api_client.has_method("advance_to_next_event")
		"telemetry.inspect_packet":
			return mission_root.get_node_or_null("TelemetryStation") != null and dashboard.has_method("update_telemetry") and api_client.has_method("read_telemetry")
		"telemetry.select_status":
			return dashboard.has_signal("interpretation_selected") and dashboard.has_method("show_interpretation")
		"mcc.review_results":
			return mission_root.get_node_or_null("MissionDesk") != null and training.has_method("open_results")
		"mcc.acknowledge_results":
			return mission_root.get_node_or_null("MissionDesk") != null and training.has_method("_desk_action")
	return false


static func _catalog_contains(command_catalog: Array, command_name: String) -> bool:
	for item in command_catalog:
		if item is Dictionary and str(item.get("command_type", "")) == command_name:
			return true
	return false


static func _python_source_contains(command_name: String) -> bool:
	var path := ProjectSettings.globalize_path("res://../../src/patch_beyond/commands/processor.py")
	if not FileAccess.file_exists(path):
		return false
	return FileAccess.get_file_as_string(path).contains("\"%s\"" % command_name)
