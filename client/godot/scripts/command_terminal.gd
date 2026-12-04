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
var _spacecraft_visualization: Control
var _guide_monitor: Label
var _acknowledge: Button
var _next_event: Button
var _insert: Button
var _suggestion := ""
var _pause: Button
var _resume: Button
var _scale: OptionButton
var _catalog_column: VBoxContainer
var _command_selector: OptionButton
var _reference_details: Button
var _insert_selected: Button
var _selected_command := ""
var _details_expanded := false
var _history_toggle: Button
var _send_button: Button


func _ready() -> void:
	_entry.placeholder_text = tr("UI_COMMAND_PROMPT")
	_entry.text_submitted.connect(_on_text_submitted)
	_entry.gui_input.connect(_on_entry_gui_input)
	$Panel/Margin/Column/Title.text = tr("UI_TERMINAL")
	$Panel/Margin/Column/CloseButton.text = tr("UI_CLOSE")
	$Panel/Margin/Column/CloseButton.pressed.connect(func() -> void: close_requested.emit())
	_build_command_reference()
	_show_catalog_help()
	_build_training_monitors()
	_build_command_actions()
	_transcript.visible = false


func _build_training_monitors() -> void:
	var column := $Panel/Margin/Column
	_training_monitors = HBoxContainer.new()
	_training_monitors.add_theme_constant_override("separation", 10)
	column.add_child(_training_monitors)
	column.move_child(_training_monitors, 1)
	_link_monitor = _add_monitor("Link status")
	_signal_monitor = _add_monitor("Signal propagation")
	var signal_scroll := _signal_monitor.get_parent() as ScrollContainer
	signal_scroll.custom_minimum_size.y = 140.0
	signal_scroll.remove_child(_signal_monitor)
	_signal_monitor.queue_free()
	var signal_content := VBoxContainer.new()
	signal_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	signal_content.add_theme_constant_override("separation", 6)
	signal_scroll.add_child(signal_content)
	_spacecraft_visualization = preload("res://scripts/spacecraft_visualization.gd").new()
	_spacecraft_visualization.custom_minimum_size.y = 100.0
	_signal_monitor = Label.new()
	_signal_monitor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_signal_monitor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_signal_monitor.custom_minimum_size.y = 32.0
	_signal_monitor.add_theme_font_size_override("font_size", 13)
	signal_content.add_child(_spacecraft_visualization)
	signal_content.add_child(_signal_monitor)
	_guide_monitor = _add_monitor("Operational guidance")
	var link_column := _link_monitor.get_parent().get_parent()
	_acknowledge = Button.new()
	_acknowledge.text = "Acknowledge link"
	_acknowledge.pressed.connect(func() -> void: acknowledge_link.emit())
	link_column.add_child(_acknowledge)
	var signal_column := signal_scroll.get_parent()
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
	_insert = _add_operation_button(ops, "Insert objective command", _insert_command)
	_training_monitors.hide()


func _build_command_actions() -> void:
	var column := $Panel/Margin/Column
	_history_toggle = Button.new()
	_history_toggle.name = "CommandHistoryToggle"
	_history_toggle.text = "Show transmission history  +"
	_history_toggle.custom_minimum_size.y = 34
	_history_toggle.pressed.connect(func() -> void:
		_transcript.visible = not _transcript.visible
		_history_toggle.text = "Hide transmission history  −" if _transcript.visible else "Show transmission history  +"
	)
	column.add_child(_history_toggle)
	column.move_child(_history_toggle, $Panel/Margin/Column/ContentSplit.get_index())
	_send_button = Button.new()
	_send_button.name = "SendCommandButton"
	_send_button.text = "Send"
	_send_button.custom_minimum_size.y = 40
	_send_button.pressed.connect(func() -> void: _on_text_submitted(_entry.text))
	column.add_child(_send_button)
	column.move_child(_send_button, _entry.get_index() + 1)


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
	_spacecraft_visualization.update_from_state(state, link)
	_link_monitor.text = "Local simulator unavailable\nConnect to read the modeled link."
	_signal_monitor.text = "No command response yet."
	if link.is_empty():
		return
	_link_monitor.text = "%s ↔ %s\nConnected to local Python model\n%.3f km configured distance\n%.3f s one way · %.3f s expected round trip" % [
		link["ground_station"], link["target"], link["distance_km"], link["one_way_s"], link["round_trip_s"],
	]
	var commands: Array = state.get("commands", [])
	if not commands.is_empty() and commands.back() is Dictionary:
		var command: Dictionary = commands.back()
		var response: Variant = command.get("response", "")
		if response is String and not response.is_empty():
			_signal_monitor.text = "Latest response · %s" % response
		elif command.get("status") == "rejected":
			_signal_monitor.text = "Latest response · Request rejected. Review the terminal for the reason."
		else:
			_signal_monitor.text = "%s · t=%.3f s · %d pending" % [
				str(command.get("status", "Queued")),
				float(simulation.get("current_time_s", 0.0)),
				int(simulation.get("pending_event_count", 0)),
			]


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
	_send_button.disabled = pending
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
	if _selected_command.is_empty() or not _catalog_by_name.has(_selected_command):
		_selected_command = "request_telemetry" if _catalog_by_name.has("request_telemetry") else str(_catalog_by_name.keys()[0]) if not _catalog_by_name.is_empty() else ""
	_show_catalog_help()


func _build_command_reference() -> void:
	var scroll := $Panel/Margin/Column/ContentSplit/CatalogScroll as ScrollContainer
	_catalog_column = VBoxContainer.new()
	_catalog_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_catalog_column.add_theme_constant_override("separation", 8)
	scroll.remove_child(_help)
	scroll.add_child(_catalog_column)
	_command_selector = OptionButton.new()
	_command_selector.name = "SupportedCommandSelector"
	_command_selector.item_selected.connect(_on_catalog_command_selected)
	_catalog_column.add_child(_command_selector)
	_reference_details = Button.new()
	_reference_details.name = "CommandDetailsToggle"
	_reference_details.text = "Show command details"
	_reference_details.custom_minimum_size.y = 34
	_reference_details.pressed.connect(func() -> void:
		_details_expanded = not _details_expanded
		_show_catalog_help()
	)
	_catalog_column.add_child(_reference_details)
	_insert_selected = Button.new()
	_insert_selected.name = "InsertSelectedCommand"
	_insert_selected.text = "Insert command"
	_insert_selected.custom_minimum_size.y = 34
	_insert_selected.pressed.connect(_insert_selected_command)
	_catalog_column.add_child(_insert_selected)
	_help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_catalog_column.add_child(_help)


func _on_catalog_command_selected(index: int) -> void:
	if index < 0 or index >= _command_selector.item_count:
		return
	_selected_command = str(_command_selector.get_item_metadata(index))
	_details_expanded = false
	_show_catalog_help()


func _insert_selected_command() -> void:
	if not _catalog_by_name.has(_selected_command):
		return
	var definition: Dictionary = _catalog_by_name[_selected_command]
	var example := str(definition.get("valid_example", _selected_command))
	_entry.text = example if not example.is_empty() else _selected_command
	_entry.caret_column = _entry.text.length()
	_entry.grab_focus()


func show_feedback(message: String) -> void:
	_transcript.visible = true
	_history_toggle.text = "Hide transmission history  −"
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
		if is_instance_valid(_command_selector):
			_command_selector.disabled = true
			_command_selector.clear()
			_insert_selected.disabled = true
			_reference_details.hide()
		return
	if not is_instance_valid(_command_selector):
		return
	_command_selector.disabled = false
	_command_selector.clear()
	for definition in _command_catalog:
		var command_name := str(definition.get("command_type", ""))
		_command_selector.add_item(command_name)
		_command_selector.set_item_metadata(_command_selector.item_count - 1, command_name)
		if command_name == _selected_command:
			_command_selector.select(_command_selector.item_count - 1)
	if not _catalog_by_name.has(_selected_command) and not _command_catalog.is_empty():
		_selected_command = str(_command_catalog[0].get("command_type", ""))
		_command_selector.select(0)
	if not _catalog_by_name.has(_selected_command):
		return
	var command: Dictionary = _catalog_by_name[_selected_command]
	var lines := PackedStringArray([
		_selected_command,
		"Purpose · %s" % str(command.get("description", "")),
		"Expected · %s" % str(command.get("expected_response", "")),
	])
	if _details_expanded:
		lines.append("Syntax · %s" % str(command.get("syntax", _selected_command)))
		lines.append("Required · %s" % _format_parameters(command.get("required_parameters", [])))
		lines.append("Optional · %s" % _format_parameters(command.get("optional_parameters", [])))
		lines.append("Example · %s" % str(command.get("valid_example", "")))
		lines.append("Rejected commands do not change the simulated spacecraft state.")
	_help.text = "\n\n".join(lines)
	_reference_details.visible = true
	_reference_details.text = "Hide command details" if _details_expanded else "Show command details"
	_insert_selected.disabled = _submission_pending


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
