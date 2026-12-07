extends RefCounted

signal changed

const DEFINITION_PATH := "res://missions/deep_space_001.json"

var definition: Dictionary = {}
var mission_id := ""
var mission_version := 0
var session_id := ""
var current_objective_id := ""
var mission_status := "not_started"
var command_id := ""
var command_record: Dictionary = {}
var connected := false
var assistance := 0
var status := ""
var required_objective_ids: Array[String] = []
var optional_objective_ids: Array[String] = []
var completed_required_objective_ids: Array[String] = []
var completed_optional_objective_ids: Array[String] = []
var completed_commands: Array[Dictionary] = []
var recoveries: Array[String] = []
var _evidence: Dictionary = {}


func _init() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFINITION_PATH))
	if parsed is Dictionary:
		set_definition(parsed)


func set_definition(value: Dictionary) -> void:
	definition = value.duplicate(true)
	mission_id = str(definition.get("id", ""))
	mission_version = int(definition.get("version", 1))
	required_objective_ids.clear()
	optional_objective_ids.clear()
	for objective: Dictionary in definition.get("required_objectives", []):
		var id := str(objective.get("id", ""))
		if not id.is_empty() and id not in required_objective_ids:
			required_objective_ids.append(id)
	for objective: Dictionary in definition.get("optional_objectives", []):
		var id := str(objective.get("id", ""))
		if not id.is_empty() and id not in optional_objective_ids:
			optional_objective_ids.append(id)
	completed_required_objective_ids.clear()
	completed_optional_objective_ids.clear()
	completed_commands.clear()
	recoveries.clear()
	_evidence.clear()
	command_id = ""
	command_record.clear()
	status = ""
	current_objective_id = required_objective_ids[0] if not required_objective_ids.is_empty() else ""
	mission_status = "not_started"


func required_total() -> int:
	return required_objective_ids.size()


func required_completed() -> int:
	return completed_required_objective_ids.size()


func optional_total() -> int:
	return optional_objective_ids.size()


func optional_completed() -> int:
	return completed_optional_objective_ids.size()


func current() -> Dictionary:
	if current_objective_id.is_empty():
		return {}
	for objective: Dictionary in definition.get("required_objectives", []):
		if objective.get("id") == current_objective_id:
			return objective
	return {}


func current_event() -> String:
	var objective := current()
	if objective.is_empty():
		return ""
	var recorded: Array = _evidence.get(current_objective_id, [])
	for event_value in objective.get("events", []):
		var event := str(event_value)
		if event not in recorded:
			return event
	return ""


func record(event: String) -> bool:
	if event.is_empty():
		return false
	if mission_status in ["not_started", "available"]:
		return false
	var optional_recorded := record_optional(event)
	if mission_status == "completed":
		return optional_recorded
	var objective := current()
	if objective.is_empty() or event != current_event():
		return optional_recorded
	var evidence: Array = _evidence.get(current_objective_id, [])
	if event in evidence:
		return false
	evidence.append(event)
	_evidence[current_objective_id] = evidence
	var objective_id := current_objective_id
	var requirements: Array = objective.get("events", [])
	var all_evidence_received := true
	for requirement in requirements:
		if str(requirement) not in evidence:
			all_evidence_received = false
			break
	if all_evidence_received and objective_id not in completed_required_objective_ids:
		completed_required_objective_ids.append(objective_id)
		_advance_objective()
	changed.emit()
	return true


func record_optional(event: String) -> bool:
	if event.is_empty():
		return false
	for objective: Dictionary in definition.get("optional_objectives", []):
		var objective_id := str(objective.get("id", ""))
		if event not in objective.get("events", []):
			continue
		if objective_id in completed_optional_objective_ids:
			return false
		completed_optional_objective_ids.append(objective_id)
		changed.emit()
		return true
	return false


func reset_session(id: String) -> void:
	if id.is_empty() or id == session_id:
		return
	session_id = id
	completed_required_objective_ids.clear()
	completed_optional_objective_ids.clear()
	_evidence.clear()
	command_id = ""
	command_record.clear()
	completed_commands.clear()
	recoveries.clear()
	status = ""
	mission_status = "available"
	current_objective_id = required_objective_ids[0] if not required_objective_ids.is_empty() else ""
	changed.emit()


func start_mission() -> bool:
	if mission_status not in ["not_started", "available"] or session_id.is_empty() or not connected:
		return false
	mission_status = "active"
	status = ""
	if current_event() == "mission_start":
		return record("mission_start")
	changed.emit()
	return true


func accept_command(command: Dictionary, station_authorized := true) -> void:
	if not station_authorized:
		status = "Return to the required mission station before submitting this action."
		changed.emit()
		return
	var event := current_event()
	var objective := current()
	if not connected or objective.is_empty():
		return
	var expected: Dictionary = objective.get("commands", {})
	if not expected.has(event) or command.get("command_type") != expected[event]:
		return
	var new_command_id := str(command.get("command_id", ""))
	if (
		new_command_id.is_empty()
		or command.get("status") != "in_transit"
		or not command.has("scheduled_arrival_time_s")
	):
		status = "Python did not confirm a scheduled request. Review the response and try again."
		changed.emit()
		return
	command_id = new_command_id
	command_record = command.duplicate(true)
	status = ""
	record(event)
	if command.has("scheduled_arrival_time_s"):
		record("departure")


func ingest_state(state: Dictionary, station_authorized := true) -> void:
	if command_id.is_empty() or state.get("session_id") != session_id or not connected:
		return
	# Arrival, processing and response are mission actions at COM-01. Preserve the
	# Python result until the player is physically back at its required station.
	if current_event() in ["arrival", "processing", "response"] and not station_authorized:
		return
	for command: Dictionary in state.get("commands", []):
		if command.get("command_id") != command_id:
			continue
		if command.get("status") == "rejected":
			status = "Python rejected the request. Check the allowed values and submit it again."
			recoveries.append(str(command.get("response", status)))
			command_id = ""
			command_record.clear()
			changed.emit()
			return
		if command.has("scheduled_arrival_time_s"):
			record("departure")
		match command.get("status"):
			"processing":
				record("arrival")
			"response_in_transit", "completed":
				record("arrival")
				record("processing")
		if command.get("status") == "completed" and command.get("response_time_s") != null:
			var response_event := "status_response" if command.get("command_type") == "get_state" else "response"
			if not record(response_event):
				return
			command_record = command.duplicate(true)
			if _command_index(command_id) < 0:
				completed_commands.append(command_record)
			command_id = ""
			return


func summary() -> Dictionary:
	var objective := current()
	var event := current_event()
	var actions: Dictionary = objective.get("actions", {}) if not objective.is_empty() else {}
	var expected: Dictionary = objective.get("expected_by_event", {}) if not objective.is_empty() else {}
	var commands: Dictionary = objective.get("commands", {}) if not objective.is_empty() else {}
	return {
		"mission_id": mission_id,
		"mission_title": str(definition.get("title", "Mission")),
		"mission_version": mission_version,
		"session_id": session_id,
		"required_objective_ids": required_objective_ids.duplicate(),
		"optional_objective_ids": optional_objective_ids.duplicate(),
		"completed_required_objective_ids": completed_required_objective_ids.duplicate(),
		"completed_optional_objective_ids": completed_optional_objective_ids.duplicate(),
		"current_objective_id": current_objective_id,
		"current_objective": str(objective.get("objective", "Mission complete")),
		"current_station": str(objective.get("station_by_event", {}).get(event, objective.get("station", ""))),
		"current_room": str(objective.get("room", "")),
		"current_event": event,
		"action": str(actions.get(event, objective.get("action", ""))),
		"expected": str(expected.get(event, objective.get("expected", ""))),
		"command": str(commands.get(event, "")),
		"required_completed": required_completed(),
		"required_total": required_total(),
		"optional_completed": optional_completed(),
		"optional_total": optional_total(),
		"mission_status": mission_status,
		"status": status,
	}


func details() -> String:
	var lines := PackedStringArray()
	lines.append("%s · %d/%d required objectives" % [definition.get("title", "Mission"), required_completed(), required_total()])
	lines.append("Mission ID: %s · Version %d · Session: %s" % [mission_id, mission_version, session_id if not session_id.is_empty() else "not started"])
	for objective: Dictionary in definition.get("required_objectives", []):
		var objective_id := str(objective.get("id", ""))
		var complete := objective_id in completed_required_objective_ids
		lines.append("%s %s. %s" % ["✓" if complete else "○", objective.get("order", ""), objective.get("objective", objective_id)])
		if not complete:
			lines.append("  %s" % objective.get("action", ""))
	if not optional_objective_ids.is_empty():
		lines.append("Optional objectives · %d/%d" % [optional_completed(), optional_total()])
		for objective: Dictionary in definition.get("optional_objectives", []):
			var objective_id := str(objective.get("id", ""))
			lines.append("%s %s" % ["✓" if objective_id in completed_optional_objective_ids else "○", objective.get("objective", objective_id)])
	return "\n".join(lines)


func description(runtime_state: Dictionary = {}, interaction_key := "E") -> String:
	var state := summary()
	if mission_status == "completed":
		return "%d/%d required objectives complete. Review results at MCC-01." % [required_completed(), required_total()]
	if mission_status == "not_started":
		return "Go to MCC-01, review the briefing, and select Start Mission. The simulator connects when you confirm."
	if mission_status == "available":
		return "Mission available at MCC-01. Review the briefing and select Start Mission."
	if session_id.is_empty() or not connected:
		return "The mission is active. Reconnect to the local simulator to continue."
	if current_objective_id == "receive-response":
		if current_event() == "response":
			var simulation: Dictionary = runtime_state.get("simulation", {})
			var pending := int(simulation.get("pending_event_count", 0))
			if pending <= 0:
				return "At COM-01, check the command status. No Python event is pending; if the request was rejected, correct it in the terminal and select Send."
			return "At COM-01, select Next Event in Signal Propagation%s until Python reports Response received. The virtual clock is paused, so waiting alone will not advance it." % (" (%d pending)" % pending if pending > 1 else "")
		if current_event() == "telemetry":
			return "Go to TLM-01 and press %s. Inspect the delivered status, unit, reception time, and Python provenance." % interaction_key
	if assistance >= 2:
		return "%d/%d objectives complete." % [required_completed(), required_total()]
	var action := str(state["action"])
	var lines := PackedStringArray([action]) if not action.is_empty() else PackedStringArray()
	if assistance == 0 and not str(state["command"]).is_empty():
		var objective := current()
		var purpose_by_event: Dictionary = objective.get("purpose_by_event", {})
		lines.append("%s — %s" % [state["command"], purpose_by_event.get(state["current_event"], "Submit the supported command.")])
	if not status.is_empty():
		lines.append(status)
	return "\n".join(lines)


func contextual_help(runtime_state: Dictionary = {}, interaction_key := "E") -> String:
	var state := summary()
	var objective := current()
	if mission_status == "completed":
		return "MISSION COMPLETE\nReview your results at MCC-01. Use Restart Mission only if you want to reset the Python session and replay."
	var destination := str(state.get("current_station", "MCC-01"))
	var action := description(runtime_state, interaction_key)
	var expected := str(state.get("expected", ""))
	var reason := status
	if reason.is_empty():
		if current_objective_id == "receive-response" and current_event() == "response":
			var simulation: Dictionary = runtime_state.get("simulation", {})
			var pending := int(simulation.get("pending_event_count", 0))
			if pending > 0 and str(simulation.get("status", "paused")) == "paused":
				reason = "The Python virtual clock is paused and %d event(s) are queued." % pending
			elif pending == 0:
				reason = "Python reports no queued event yet; check the command state at COM-01."
			else:
				reason = "Python has not confirmed the response event yet."
		elif current_objective_id == "receive-response" and current_event() == "telemetry":
			reason = "The response arrived; the objective remains open until the packet is inspected at TLM-01."
		else:
			reason = "This objective advances only after the displayed operation is completed."
	var objective_name := str(objective.get("objective", "Mission objective"))
	var key_hint := "Use %s to interact." % interaction_key if destination in ["MCC-01", "COM-01", "TLM-01", "COM access"] else ""
	return "CURRENT OBJECTIVE\n%s\n\nDESTINATION\n%s\n\nACTION\n%s\n%s\n\nEXPECTED RESULT\n%s\n\nWHY IT IS STILL INCOMPLETE\n%s" % [objective_name, destination, action, key_hint, expected, reason]


func _advance_objective() -> void:
	current_objective_id = ""
	for objective_id in required_objective_ids:
		if objective_id not in completed_required_objective_ids:
			current_objective_id = objective_id
			mission_status = "active"
			return
	mission_status = "completed"


func _command_index(id: String) -> int:
	for index in range(completed_commands.size()):
		if completed_commands[index].get("command_id") == id:
			return index
	return -1
