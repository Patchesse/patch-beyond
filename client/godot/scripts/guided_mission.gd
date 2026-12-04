extends RefCounted

signal changed

var definition: Dictionary
var index := 0
var session_id := ""
var command_id := ""
var command_record: Dictionary = {}
var connected := false
var assistance := 0
var status := ""
var completed_commands: Array[Dictionary] = []
var recoveries: Array[String] = []

func _init() -> void:
	definition = JSON.parse_string(FileAccess.get_file_as_string(
		"res://missions/deep_space_001.json"
	))

func current() -> Dictionary:
	var steps: Array = definition["steps"]
	return steps[index] if index < steps.size() else {}

func record(event: String) -> bool:
	if current().get("event") != event:
		return false
	if event not in ["session", "briefing", "approach_door", "door_open", "com_near"] and not connected:
		return false
	index += 1
	status = ""
	changed.emit()
	return true

func reset_session(id: String) -> void:
	if id.is_empty() or id == session_id:
		return
	session_id = id
	index = 0
	command_id = ""
	command_record.clear()
	completed_commands.clear()
	recoveries.clear()
	record("session")

func accept_command(command: Dictionary) -> void:
	var event := str(current().get("event", ""))
	if event not in ["status_command", "command"] or not connected:
		return
	if command.get("command_type") != current().get("command"):
		return
	command_id = str(command.get("command_id", ""))
	if command_id.is_empty():
		return
	command_record = command.duplicate(true)
	record(event)
	if command.has("submission_time_s") and command.has("scheduled_arrival_time_s"):
		record("departure")

func ingest_state(state: Dictionary) -> void:
	if command_id.is_empty() or state.get("session_id") != session_id or not connected:
		return
	for command: Dictionary in state.get("commands", []):
		if command.get("command_id") != command_id:
			continue
		if command.has("scheduled_arrival_time_s"):
			record("departure")
		match command.get("status"):
			"processing":
				record("arrival")
			"response_in_transit", "completed", "rejected":
				record("arrival")
				record("processing")
		if command.get("status") == "rejected":
			var retry := "status_command" if command.get("command_type") == "get_state" else "command"
			var steps: Array = definition["steps"]
			for candidate in range(steps.size()):
				if steps[candidate]["event"] == retry:
					index = candidate
					break
			command_id = ""
			command_record.clear()
			status = "Request rejected. Return to COM-01 and retry."
			recoveries.append(str(command.get("response", status)))
			changed.emit()
			return
		if command.get("status") == "completed" and command.get("response_time_s") != null:
			if record("status_response") or record("response"):
				command_record = command.duplicate(true)
				completed_commands.append(command_record)
		return

func description() -> String:
	var step := current()
	var steps: Array = definition["steps"]
	if step.is_empty():
		return "Training completed · %d/%d\nUse Reset simulation to repeat." % [index, steps.size()]
	var lines := PackedStringArray([
		"Step %d/%d · %s" % [index + 1, steps.size(), step["objective"]],
		"%d completed · %d remaining" % [index, steps.size() - index],
	])
	if assistance < 2:
		lines.append("%s · %s" % [step["room"], step["station"]])
	if assistance == 0:
		lines.append(step["action"])
		if not str(step["command"]).is_empty():
			lines.append("Command: %s\nPurpose: %s" % [step["command"], step["purpose"]])
		lines.append("Expected: %s" % step["expected"])
		if index + 1 < steps.size():
			lines.append("Next: %s" % steps[index + 1]["objective"])
	if index <= 1 and assistance < 2:
		lines.append(str(definition["description"]))
		lines.append(str(definition["context"]))
	if not connected:
		lines.append("Connect or reconnect to verify scientific progress.")
	if not status.is_empty():
		lines.append(status)
	return "\n".join(lines)
