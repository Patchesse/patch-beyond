extends Control
class_name MissionControlHud

signal connect_requested
signal pause_requested
signal resume_requested
signal step_requested
signal speed_requested(factor: float)
signal telemetry_requested
signal terminal_requested
signal mission_requested
signal menu_requested
signal help_requested

var _input_manager: PatchBeyondInputManager
var _api_label: Label
var _mission_label: Label
var _time_label: Label
var _status_label: Label
var _scale_label: Label
var _pending_label: Label
var _next_event_label: Label
var _hint_label: Label
var _message_label: Label
var _command_label: Label
var _guide: Label
var _pause_button: Button
var _resume_button: Button
var _step_button: Button
var _speed_selector: OptionButton
var _custom_scale: SpinBox
var _apply_scale_button: Button
var _has_session := false
var _is_paused := true
var _pending_events := 0
var _busy := false
var _controls_guide_visible := true


func _ready() -> void:
	_input_manager = get_node("/root/InputManager") as PatchBeyondInputManager
	_build_interface()
	_input_manager.bindings_changed.connect(_refresh_guide)
	_refresh_guide()
	_refresh_controls()


func set_connection_status(status: String) -> void:
	if not is_instance_valid(_api_label):
		return
	var key := "UI_API_DISCONNECTED"
	if status == "connected":
		key = "UI_API_CONNECTED"
	elif status == "connecting":
		key = "UI_API_CONNECTING"
	_api_label.text = tr(key)


func set_session_available(available: bool) -> void:
	_has_session = available
	_refresh_controls()


func set_operation_pending(is_pending: bool) -> void:
	_busy = is_pending
	_refresh_controls()


func update_state(state: Dictionary) -> void:
	if not is_instance_valid(_time_label):
		return
	var simulation: Dictionary = state.get("simulation", {})
	var spacecraft: Dictionary = state.get("spacecraft", {})
	_is_paused = str(simulation.get("status", "paused")) == "paused"
	_pending_events = int(simulation.get("pending_event_count", 0))
	_time_label.text = "%s: %.3f s" % [
		tr("UI_TIME"), float(simulation.get("current_time_s", 0.0))
	]
	_status_label.text = "%s: %s" % [
		tr("UI_STATUS"), tr("UI_PAUSED") if _is_paused else tr("UI_RUNNING")
	]
	_scale_label.text = "%s: ×%s" % [
		tr("UI_SCALE"), str(simulation.get("time_scale", 1.0))
	]
	_pending_label.text = "%s: %s" % [tr("UI_PENDING"), str(_pending_events)]
	var next_event: Variant = simulation.get("next_scheduled_event")
	if next_event is Dictionary:
		_next_event_label.text = "%s: %s @ %.3f s" % [
			tr("UI_NEXT_EVENT"),
			str(next_event.get("event_type", "event")),
			float(next_event.get("scheduled_time_s", 0.0)),
		]
	else:
		_next_event_label.text = "%s: —" % tr("UI_NEXT_EVENT")
	_mission_label.text = "%s: %s" % [
		tr("UI_MISSION_STATUS"),
		str(spacecraft.get("operational_status", tr("UI_UNKNOWN"))),
	]
	if _speed_selector != null:
		var scale := float(simulation.get("time_scale", 1.0))
		for index in range(_speed_selector.item_count):
			if is_equal_approx(float(_speed_selector.get_item_metadata(index)), scale):
				_speed_selector.select(index)
	if _custom_scale != null:
		_custom_scale.value = float(simulation.get("time_scale", 1.0))
	_refresh_controls()


func set_interaction_hint(prompt: String = "") -> void:
	if is_instance_valid(_hint_label):
		_hint_label.text = prompt


func set_current_command(command: Dictionary) -> void:
	if not is_instance_valid(_command_label):
		return
	if command.is_empty():
		_command_label.text = tr("UI_COMMAND_NONE")
		return
	_command_label.text = "%s %s — %s" % [
		str(command.get("command_id", "")),
		str(command.get("command_type", "")),
		str(command.get("status", tr("UI_UNKNOWN"))),
	]


func show_message(message: String) -> void:
	if is_instance_valid(_message_label):
		_message_label.text = message


func show_error(message: String) -> void:
	show_message("%s %s" % [tr("UI_ERROR"), message])


func toggle_controls_guide() -> void:
	_controls_guide_visible = not _controls_guide_visible
	_guide.visible = _controls_guide_visible


func set_controls_guide_visible(is_visible: bool) -> void:
	_controls_guide_visible = is_visible
	if is_instance_valid(_guide):
		_guide.visible = is_visible


func restore_focus() -> void:
	var connect_button := find_child("ConnectButton", true, false) as Button
	if connect_button != null:
		connect_button.grab_focus()


func _build_interface() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var top_panel := PanelContainer.new()
	top_panel.name = "PersistentHUD"
	top_panel.anchor_left = 0.0
	top_panel.anchor_right = 1.0
	top_panel.anchor_top = 0.0
	top_panel.anchor_bottom = 0.0
	top_panel.offset_bottom = 188.0
	add_child(top_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	top_panel.add_child(column)
	var title_row := HBoxContainer.new()
	column.add_child(title_row)
	var title := Label.new()
	title.text = tr("UI_TITLE")
	title.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	_api_label = Label.new()
	_api_label.text = tr("UI_API_DISCONNECTED")
	title_row.add_child(_api_label)
	var state_row := HBoxContainer.new()
	column.add_child(state_row)
	_mission_label = _add_label(state_row, tr("UI_MISSION_STATUS"))
	_time_label = _add_label(state_row, "%s: —" % tr("UI_TIME"))
	_status_label = _add_label(state_row, "%s: —" % tr("UI_STATUS"))
	var simulation_details_row := HBoxContainer.new()
	column.add_child(simulation_details_row)
	_scale_label = _add_label(simulation_details_row, "%s: —" % tr("UI_SCALE"))
	_pending_label = _add_label(simulation_details_row, "%s: —" % tr("UI_PENDING"))
	_next_event_label = _add_label(simulation_details_row, "%s: —" % tr("UI_NEXT_EVENT"))
	_command_label = _add_label(column, tr("UI_COMMAND_NONE"))
	var control_row := HBoxContainer.new()
	control_row.add_theme_constant_override("separation", 4)
	column.add_child(control_row)
	_add_button(control_row, "ConnectButton", tr("UI_CONNECT"), func() -> void: connect_requested.emit())
	_pause_button = _add_button(control_row, "PauseButton", tr("UI_PAUSE"), func() -> void: pause_requested.emit())
	_resume_button = _add_button(control_row, "ResumeButton", tr("UI_RESUME"), func() -> void: resume_requested.emit())
	_step_button = _add_button(control_row, "NextEventButton", tr("UI_STEP"), func() -> void: step_requested.emit())
	_speed_selector = OptionButton.new()
	_speed_selector.name = "TimeScalePresets"
	for factor in [1.0, 10.0, 100.0, 1000.0, 10000.0]:
		_speed_selector.add_item("×%s" % str(int(factor)))
		_speed_selector.set_item_metadata(_speed_selector.item_count - 1, factor)
	_speed_selector.item_selected.connect(_on_speed_selected)
	control_row.add_child(_speed_selector)
	_custom_scale = SpinBox.new()
	_custom_scale.name = "CustomTimeScale"
	_custom_scale.min_value = 0.01
	_custom_scale.max_value = 10000.0
	_custom_scale.step = 0.01
	_custom_scale.value = 1.0
	_custom_scale.custom_minimum_size.x = 82.0
	_custom_scale.tooltip_text = tr("UI_CUSTOM_SCALE_TOOLTIP")
	control_row.add_child(_custom_scale)
	_apply_scale_button = _add_button(control_row, "ApplyScaleButton", tr("UI_APPLY_SCALE"), func() -> void: speed_requested.emit(_custom_scale.value))
	var navigation_row := HBoxContainer.new()
	navigation_row.add_theme_constant_override("separation", 4)
	column.add_child(navigation_row)
	_add_button(navigation_row, "TelemetryButton", tr("UI_TELEMETRY"), func() -> void: telemetry_requested.emit())
	_add_button(navigation_row, "TerminalButton", tr("UI_TERMINAL"), func() -> void: terminal_requested.emit())
	_add_button(navigation_row, "MissionButton", tr("MENU_MISSION_INFO"), func() -> void: mission_requested.emit())
	_add_button(navigation_row, "HelpButton", tr("MENU_HELP"), func() -> void: help_requested.emit())
	_add_button(navigation_row, "MenuButton", tr("MENU_TITLE"), func() -> void: menu_requested.emit())
	_message_label = _add_label(column, "")
	_message_label.add_theme_color_override("font_color", Color("ffd36e"))
	_hint_label = Label.new()
	_hint_label.name = "InteractionPrompt"
	_hint_label.anchor_left = 0.02
	_hint_label.anchor_right = 0.48
	_hint_label.anchor_top = 0.91
	_hint_label.anchor_bottom = 0.99
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.add_theme_font_size_override("font_size", 13)
	add_child(_hint_label)
	_guide = Label.new()
	_guide.name = "CompactControlsGuide"
	_guide.anchor_left = 0.5
	_guide.anchor_right = 0.99
	_guide.anchor_top = 0.84
	_guide.anchor_bottom = 0.99
	_guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide.add_theme_font_size_override("font_size", 12)
	add_child(_guide)


func _add_label(parent: Node, text_value: String) -> Label:
	var label := Label.new()
	label.text = text_value
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _add_button(parent: Node, node_name: String, text_value: String, callback: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text_value
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _refresh_controls() -> void:
	if _pause_button == null:
		return
	_pause_button.disabled = not _has_session or _is_paused or _busy
	_resume_button.disabled = not _has_session or not _is_paused or _busy
	_step_button.disabled = not _has_session or _pending_events <= 0 or _busy
	_speed_selector.disabled = not _has_session or _busy
	_custom_scale.editable = _has_session and not _busy
	_apply_scale_button.disabled = not _has_session or _busy
	_pause_button.tooltip_text = _control_reason(_has_session, _busy, _is_paused, "UI_PAUSE_DISABLED")
	_resume_button.tooltip_text = _control_reason(_has_session, _busy, not _is_paused, "UI_RESUME_DISABLED")
	_step_button.tooltip_text = (
		tr("UI_OPERATION_PENDING") if _busy else
		tr("UI_CONNECT_REQUIRED") if not _has_session else
		tr("UI_NO_PENDING_EVENTS") if _pending_events <= 0 else ""
	)
	var connect_button := find_child("ConnectButton", true, false) as Button
	if connect_button != null:
		connect_button.disabled = _busy
		connect_button.tooltip_text = tr("UI_OPERATION_PENDING") if _busy else tr("UI_CONNECT_TOOLTIP")


func _control_reason(
	has_session: bool,
	busy: bool,
	is_inapplicable: bool,
	state_reason: String
) -> String:
	if busy:
		return tr("UI_OPERATION_PENDING")
	if not has_session:
		return tr("UI_CONNECT_REQUIRED")
	if is_inapplicable:
		return tr(state_reason)
	return ""


func _refresh_guide() -> void:
	if not is_instance_valid(_guide):
		return
	_guide.text = "%s %s %s %s — %s | %s — %s | %s — %s\n%s — %s | %s — %s | %s — %s\n%s — %s | %s — %s" % [
		_input_manager.get_binding_text("move_up"),
		_input_manager.get_binding_text("move_left"),
		_input_manager.get_binding_text("move_down"),
		_input_manager.get_binding_text("move_right"),
		tr("HELP_MOVE_SHORT"),
		_input_manager.get_binding_text("sprint"),
		tr("HELP_RUN_SHORT"),
		_input_manager.get_binding_text("crouch"),
		tr("HELP_CROUCH_SHORT"),
		_input_manager.get_binding_text("jump"),
		tr("HELP_JUMP_SHORT"),
		_input_manager.get_binding_text("interact"),
		tr("HELP_INTERACT_SHORT"),
		_input_manager.get_binding_text("toggle_simulation_pause"),
		tr("HELP_PAUSE_SHORT"),
		_input_manager.get_binding_text("open_help"),
		tr("HELP_SHORT"),
		_input_manager.get_binding_text("open_menu"),
		tr("HELP_MENU_SHORT"),
	]
	_guide.visible = _controls_guide_visible


func _on_speed_selected(index: int) -> void:
	var factor: Variant = _speed_selector.get_item_metadata(index)
	if factor is float or factor is int:
		speed_requested.emit(float(factor))
