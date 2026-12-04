extends Control
class_name VirtualCommandTerminal

signal command_submitted(command_type: String, parameters: Dictionary)
signal close_requested
signal acknowledge_link
signal next_event_requested
signal clock_action_requested(action: String, factor: float)

@onready var _transcript: RichTextLabel = $Panel/Margin/Column/ContentSplit/Transcript
@onready var _entry: LineEdit = $Panel/Margin/Column/Entry
@onready var _help: Label = $Panel/Margin/Column/ContentSplit/CatalogScroll/Help

var _last_command_state: Dictionary = {}
var _command_catalog: Array[Dictionary] = []
var _catalog_by_name: Dictionary = {}
var _command_history: Array[String] = []
var _history_index := -1
var _submission_pending := false
var _training_monitors: HBoxContainer
var _link_monitor: Label
var _signal_monitor: Label
var _guide_monitor: Label
var _acknowledge: Button
var _next_event: Button
var _insert: Button
var _suggestion := ""
var _pause: Button
var _resume: Button
var _scale: OptionButton


func _ready() -> void:
	_entry.placeholder_text = tr("UI_COMMAND_PROMPT")
	_entry.text_submitted.connect(_on_text_submitted)
	_entry.gui_input.connect(_on_entry_gui_input)
	$Panel/Margin/Column/Title.text = tr("UI_TERMINAL")
	$Panel/Margin/Column/CloseButton.text = tr("UI_CLOSE")
	$Panel/Margin/Column/CloseButton.pressed.connect(func() -> void: close_requested.emit())
	_show_catalog_help()
	_build_training_monitors()


func _build_training_monitors() -> void:
	var column := $Panel/Margin/Column
	_training_monitors = HBoxContainer.new()
	_training_monitors.add_theme_constant_override("separation", 10)
	column.add_child(_training_monitors)
	column.move_child(_training_monitors, 1)
	_link_monitor = _add_monitor("Link status")
	_signal_monitor = _add_monitor("Signal propagation")
	_guide_monitor = _add_monitor("Operational guidance")
	var link_column := _link_monitor.get_parent().get_parent()
	_acknowledge = Button.new()
	_acknowledge.text = "Acknowledge link"
	_acknowledge.pressed.connect(func() -> void: acknowledge_link.emit())
	link_column.add_child(_acknowledge)
	var signal_column := _signal_monitor.get_parent().get_parent()
	_next_event = Button.new()
	_next_event.text = "Next Event"
	_next_event.pressed.connect(func() -> void: next_event_requested.emit())
	signal_column.add_child(_next_event)
	var ops := HBoxContainer.new()
	column.add_child(ops)
	column.move_child(ops, 2)
	ops.visible = false
	_training_monitors.visibility_changed.connect(func() -> void: ops.visible = _training_monitors.visible)
	_pause = _add_operation_button(ops, "Pause clock", func() -> void: clock_action_requested.emit("pause", 0.0))
	_resume = _add_operation_button(ops, "Resume clock", func() -> void: clock_action_requested.emit("resume", 0.0))
	_scale = OptionButton.new()
	for factor in [1.0, 10.0, 100.0, 1000.0, 10000.0]:
		_scale.add_item("Clock ×%d" % int(factor))
		_scale.set_item_metadata(_scale.item_count - 1, factor)
	_scale.item_selected.connect(func(index: int) -> void:
		clock_action_requested.emit("scale", float(_scale.get_item_metadata(index)))
	)
	ops.add_child(_scale)
	_insert = _add_operation_button(ops, "Insert suggested command", _insert_command)
	_training_monitors.hide()


func _add_operation_button(parent: Control, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 36
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _insert_command() -> void:
	if _insert.disabled:
		return
	_entry.text = _suggestion
	_entry.caret_column = _entry.text.length()
	_entry.grab_focus()


func _add_monitor(title: String) -> Label:
	var surface := PanelContainer.new()
	surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_training_monitors.add_child(surface)
	var column := VBoxContainer.new()
	surface.add_child(column)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_color_override("font_color", Color("62dceb"))
	column.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 130)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var content := Label.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_theme_font_size_override("font_size", 14)
	scroll.add_child(content)
	return content


func update_training(state: Dictionary, instructions: String, at_com: bool, suggestion: String) -> void:
	_training_monitors.visible = at_com
	$Panel/Margin/Column/Title.text = "COM-01 · Communications" if at_com else tr("UI_TERMINAL")
	if not at_com:
		return
	var link: Dictionary = state.get("link", {})
	var simulation: Dictionary = state.get("simulation", {})
	_suggestion = suggestion
	_insert.disabled = suggestion.is_empty() or not _catalog_by_name.has(suggestion) or _submission_pending
	_acknowledge.disabled = link.is_empty()
	_next_event.disabled = int(simulation.get("pending_event_count", 0)) == 0
	_pause.disabled = simulation.get("status") != "running"
	_resume.disabled = simulation.get("status") != "paused"
	_scale.disabled = simulation.is_empty()
	for index in range(_scale.item_count):
		if is_equal_approx(float(_scale.get_item_metadata(index)), float(simulation.get("time_scale", 1.0))):
			_scale.select(index)
	if _guide_monitor.text != instructions:
		_guide_monitor.text = instructions
	_link_monitor.text = "Local link unavailable"
	_signal_monitor.text = "Earth → Spacecraft → Earth\nAwaiting a virtual command"
	if link.is_empty():
		return
	_link_monitor.text = "%s → %s\nLocal link connected\n%.3f km · %.3f s one way\n%.3f s processing · %.3f s round trip" % [
		link["ground_station"], link["target"], link["distance_km"], link["one_way_s"],
		link["processing_s"], link["round_trip_s"],
	]
	_link_monitor.text += "\nVirtual link: training model ready · Calculated timing"
	var commands: Array = state.get("commands", [])
	if commands.is_empty():
		return
	var command: Dictionary = commands.back()
	var phase := {
		"in_transit": "Earth → outbound → Spacecraft",
		"processing": "Earth · Spacecraft processing",
		"response_in_transit": "Earth ← inbound ← Spacecraft",
		"completed": "Earth · Response received",
		"rejected": "Earth · Rejection received",
	}
	_signal_monitor.text = "%s\nSent %.3f s · target arrival %.3f s\nProcessing %.3f s · virtual clock %.3f s\nPending events %d" % [
		phase.get(command.get("status"), "Awaiting confirmed phase"),
		command["submission_time_s"], command["scheduled_arrival_time_s"], link["processing_s"],
		simulation["current_time_s"], simulation["pending_event_count"],
	]
	if command.get("response_time_s") != null:
		_signal_monitor.text += "\nReturn received %.3f s" % float(command["response_time_s"])
	elif command.get("status") == "response_in_transit":
		var scheduled: Variant = simulation.get("next_scheduled_event")
		if scheduled is Dictionary and scheduled.get("event_type") == "communication.response_arrival":
			_signal_monitor.text += "\nNext return event %.3f s" % float(scheduled["scheduled_time_s"])


func focus_entry() -> void:
	_entry.grab_focus()


func begin_session() -> void:
	_last_command_state.clear()
	_command_history.clear()
	_history_index = -1
	_transcript.clear()
	_transcript.append_text(tr("UI_TERMINAL_NOTICE"))
	_submission_pending = false
	_entry.editable = true


func set_submission_pending(pending: bool) -> void:
	_submission_pending = pending
	_entry.editable = not pending
	if pending:
		show_feedback(tr("UI_COMMAND_SUBMITTING"))


func set_command_catalog(commands: Array) -> void:
	_command_catalog.clear()
	_catalog_by_name.clear()
	for item in commands:
		if not item is Dictionary:
			continue
		var definition: Dictionary = item
		var name := str(definition.get("command_type", ""))
		if name.is_empty():
			continue
		_command_catalog.append(definition.duplicate(true))
		_catalog_by_name[name] = definition.duplicate(true)
	_show_catalog_help()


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
		var line := "%s: %s %s\n%s: %.3f s | %s: %.3f s | %s: %s | %s: %s" % [
			tr("UI_COMMAND_ID"),
			command_id,
			str(command.get("command_type", "command")),
			tr("UI_COMMAND_SUBMISSION_TIME"),
			float(command.get("submission_time_s", 0.0)),
			tr("UI_COMMAND_ARRIVAL_TIME"),
			float(command.get("scheduled_arrival_time_s", 0.0)),
			tr("UI_COMMAND_STATUS"),
			str(command.get("status", "unknown")),
			tr("UI_COMMAND_PROCESSING"),
			str(command.get("processing_status", "unknown")),
		]
		var response_time: Variant = command.get("response_time_s")
		if response_time is float or response_time is int:
			line += "\n%s: %.3f s" % [tr("UI_COMMAND_RESPONSE_TIME"), float(response_time)]
		var response: Variant = command.get("response")
		if response is String and not response.is_empty():
			line += "\n%s: %s" % [tr("UI_COMMAND_RESPONSE"), response]
		var errors: Variant = command.get("validation_errors", [])
		if errors is Array and not errors.is_empty():
			var error_texts := PackedStringArray()
			for error_value in errors:
				error_texts.append(str(error_value))
			line += "\n%s: %s" % [tr("UI_COMMAND_ERROR_DETAILS"), "; ".join(error_texts)]
		_transcript.append_text("\n%s\n" % _escape_bbcode(line))


func _on_text_submitted(raw_text: String) -> void:
	if _submission_pending:
		return
	var input := raw_text.strip_edges()
	_entry.clear()
	if input.is_empty():
		return
	_transcript.append_text("\n> %s\n" % _escape_bbcode(input))
	var result := _parse_command(input)
	if not bool(result.get("valid", false)):
		show_feedback(str(result.get("error", tr("UI_TERMINAL_UNKNOWN"))))
		return
	_command_history.append(input)
	_history_index = _command_history.size()
	var command_type := str(result["command_type"])
	var parameters: Dictionary = result["parameters"]
	command_submitted.emit(command_type, parameters)


func _parse_command(input: String) -> Dictionary:
	var parts := input.split(" ", false)
	var command_type := parts[0]
	if not _catalog_by_name.has(command_type):
		return {
			"valid": false,
			"error": "%s %s" % [tr("UI_TERMINAL_UNKNOWN"), _catalog_names()],
		}
	var definition: Dictionary = _catalog_by_name[command_type]
	var required: Array = definition.get("required_parameters", [])
	var optional: Array = definition.get("optional_parameters", [])
	var parameters: Dictionary = {}
	var supplied := parts.size() - 1
	if supplied < required.size() or supplied > required.size() + optional.size():
		return {
			"valid": false,
			"error": "%s %s" % [tr("UI_TERMINAL_USAGE"), str(definition.get("syntax", command_type))],
		}
	var schemas: Array = required + optional
	for index in range(supplied):
		var schema: Dictionary = schemas[index]
		var parameter_name := str(schema.get("name", ""))
		var value := parts[index + 1]
		var allowed: Variant = schema.get("allowed_values", [])
		if allowed is Array and not allowed.is_empty() and value not in allowed:
			return {
				"valid": false,
				"error": "%s: %s" % [tr("UI_TERMINAL_ALLOWED_VALUES"), ", ".join(PackedStringArray(allowed))],
			}
		parameters[parameter_name] = value
	return {"valid": true, "command_type": command_type, "parameters": parameters}


func _on_entry_gui_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_TAB:
		_complete_command()
		_entry.accept_event()
	elif event.keycode == KEY_UP:
		_navigate_history(-1)
		_entry.accept_event()
	elif event.keycode == KEY_DOWN:
		_navigate_history(1)
		_entry.accept_event()


func _complete_command() -> void:
	var prefix := _entry.text.strip_edges()
	var matches: Array[String] = []
	for command in _catalog_by_name:
		if str(command).begins_with(prefix):
			matches.append(str(command))
	if matches.size() == 1:
		var definition: Dictionary = _catalog_by_name[matches[0]]
		_entry.text = matches[0]
		if not (definition.get("required_parameters", []) as Array).is_empty():
			_entry.text += " "
		_entry.caret_column = _entry.text.length()
	elif matches.size() > 1:
		show_feedback("%s: %s" % [tr("UI_TERMINAL_MATCHES"), ", ".join(PackedStringArray(matches))])


func _navigate_history(direction: int) -> void:
	if _command_history.is_empty():
		return
	_history_index = clampi(_history_index + direction, 0, _command_history.size())
	_entry.text = "" if _history_index == _command_history.size() else _command_history[_history_index]
	_entry.caret_column = _entry.text.length()


func _show_catalog_help() -> void:
	if _command_catalog.is_empty():
		_help.text = tr("UI_TERMINAL_CATALOG_WAITING")
		return
	var lines := PackedStringArray()
	for definition in _command_catalog:
		lines.append("%s — %s" % [str(definition.get("syntax", "")), str(definition.get("description", ""))])
		lines.append("  %s: %s" % [tr("UI_COMMAND_REQUIRED"), _format_parameters(definition.get("required_parameters", []))])
		lines.append("  %s: %s" % [tr("UI_COMMAND_OPTIONAL"), _format_parameters(definition.get("optional_parameters", []))])
		lines.append("  %s: %s" % [tr("UI_COMMAND_EXAMPLE"), str(definition.get("valid_example", ""))])
		lines.append("  %s: %s" % [tr("UI_COMMAND_EXPECTED"), str(definition.get("expected_response", ""))])
		lines.append("  Check the parameter count and allowed values if the command is rejected.")
	_help.text = "\n".join(lines)


func _format_parameters(value: Variant) -> String:
	if not value is Array or value.is_empty():
		return tr("UI_COMMAND_NONE_REQUIRED")
	var parts := PackedStringArray()
	for parameter_value in value:
		if not parameter_value is Dictionary:
			continue
		var parameter: Dictionary = parameter_value
		parts.append("%s (%s)" % [str(parameter.get("name", "")), str(parameter.get("type", "value"))])
	return ", ".join(parts)


func _catalog_names() -> String:
	return ", ".join(PackedStringArray(_catalog_by_name.keys()))


func _escape_bbcode(value: String) -> String:
	return value.replace("[", "[​")
