extends Control
class_name VirtualCommandTerminal

signal command_submitted(command_type: String, parameters: Dictionary)
signal close_requested

@onready var _transcript: RichTextLabel = $Panel/Margin/Column/Transcript
@onready var _entry: LineEdit = $Panel/Margin/Column/Entry

var _last_command_state: Dictionary = {}

func _ready() -> void:
	_entry.placeholder_text = tr("UI_COMMAND_PROMPT")
	_entry.text_submitted.connect(_on_text_submitted)
	$Panel/Margin/Column/Title.text = tr("UI_TERMINAL")
	$Panel/Margin/Column/Help.text = tr("UI_TERMINAL_HELP")
	$Panel/Margin/Column/CloseButton.text = tr("UI_CLOSE")
	$Panel/Margin/Column/CloseButton.pressed.connect(func() -> void: close_requested.emit())

func focus_entry() -> void:
	_entry.grab_focus()

func begin_session() -> void:
	_last_command_state.clear()
	_transcript.clear()
	_transcript.append_text("Commands are virtual. No shell or Python code is executed.")

func show_feedback(message: String) -> void:
	_transcript.append_text("\n[color=#ffd36e]%s[/color]\n" % _escape_bbcode(message))

func update_commands(commands: Array) -> void:
	for item in commands:
		if not item is Dictionary:
			continue
		var command: Dictionary = item
		var command_id := str(command.get("command_id", "unknown"))
		var snapshot := JSON.stringify(command, "", false)
		if _last_command_state.get(command_id, "") == snapshot:
			continue
		_last_command_state[command_id] = snapshot
		var line := "[%s] %s | sent t=%.3f s | %s | arrival t=%.3f s | processing: %s" % [
			command_id,
			str(command.get("command_type", "command")),
			float(command.get("submission_time_s", 0.0)),
			str(command.get("status", "queued")),
			float(command.get("scheduled_arrival_time_s", 0.0)),
			str(command.get("processing_status", "queued")),
		]
		var response: Variant = command.get("response")
		if response is String and not response.is_empty():
			line += "\n  response: %s" % response
		var errors: Variant = command.get("validation_errors", [])
		if errors is Array and not errors.is_empty():
			var error_texts := PackedStringArray()
			for error_value in errors:
				error_texts.append(str(error_value))
			line += "\n  validation: %s" % "; ".join(error_texts)
		_transcript.append_text("\n%s\n" % _escape_bbcode(line))

func _on_text_submitted(raw_text: String) -> void:
	var input := raw_text.strip_edges()
	_entry.clear()
	if input.is_empty():
		return
	_transcript.append_text("\n> %s\n" % _escape_bbcode(input))
	var parts := input.split(" ", false)
	var command_type := parts[0]
	var parameters: Dictionary = {}
	match command_type:
		"get_state", "request_telemetry":
			if parts.size() != 1:
				show_feedback(tr("UI_TERMINAL_NO_ARGUMENTS"))
				return
		"transition_state":
			if parts.size() != 2:
				show_feedback(tr("UI_TERMINAL_USAGE"))
				return
			parameters["target_state"] = parts[1]
		_:
			show_feedback("%s %s" % [tr("UI_TERMINAL_UNKNOWN"), tr("UI_TERMINAL_HELP")])
			return
	command_submitted.emit(command_type, parameters)

func _escape_bbcode(value: String) -> String:
	return value.replace("[", "[​")
