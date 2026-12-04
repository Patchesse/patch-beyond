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
var _header: PanelContainer
var _sidebar: PanelContainer
var _sidebar_toggle: Button
var _prompt_panel: PanelContainer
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
var _sidebar_open_by_user := true
var _guide_text: Label
var _connect_button: Button
signal guidance_changed(level: int)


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
	var semantic_color := "warning"
	if status == "connected":
		semantic_color = "success"
	elif status == "disconnected":
		semantic_color = "error"
	_api_label.add_theme_color_override(
		"font_color", get_theme_color(semantic_color, "MissionSemantic")
	)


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
		_prompt_panel.visible = not prompt.is_empty()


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
		_message_label.add_theme_color_override(
			"font_color", get_theme_color("warning", "MissionSemantic")
		)


func show_error(message: String) -> void:
	if is_instance_valid(_message_label):
		_message_label.text = "%s %s" % [tr("UI_ERROR"), message]
		_message_label.add_theme_color_override(
			"font_color", get_theme_color("error", "MissionSemantic")
		)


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
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_header()
	_build_simulation_sidebar()
	_build_interaction_prompt()
	_build_control_hints()
	get_viewport().size_changed.connect(_layout_for_viewport)
	_layout_for_viewport()


func _build_header() -> void:
	_header = PanelContainer.new()
	_header.name = "PersistentHUD"
	_header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_header.anchor_left = 1.0
	_header.anchor_right = 1.0
	_header.offset_left = -344.0
	_header.offset_top = 14.0
	_header.offset_right = -24.0
	_header.offset_bottom = 92.0
	_header.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_header)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_header.add_child(margin)
	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", 1)
	margin.add_child(brand)
	var title := Label.new()
	title.name = "ProductTitle"
	title.text = tr("DESIGN_BRAND_TITLE")
	title.add_theme_font_size_override("font_size", 18)
	brand.add_child(title)
	var subtitle := Label.new()
	subtitle.name = "FacilitySubtitle"
	subtitle.text = tr("DESIGN_HEADER_SUBTITLE")
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", Color("94b3c4"))
	brand.add_child(subtitle)
	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 8)
	brand.add_child(status_row)
	_api_label = Label.new()
	_api_label.name = "ApiConnectionStatus"
	_api_label.text = tr("UI_API_DISCONNECTED")
	_api_label.tooltip_text = tr("UI_CONNECT_TOOLTIP")
	_api_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_api_label.add_theme_color_override(
		"font_color", get_theme_color("warning", "MissionSemantic")
	)
	status_row.add_child(_api_label)
	_sidebar_toggle = _add_button(status_row, "SidebarToggleButton", tr("DESIGN_SIMULATION_PANEL"), _toggle_sidebar)
	_sidebar_toggle.custom_minimum_size = Vector2(120.0, 40.0)
	_sidebar_toggle.add_theme_font_size_override("font_size", 12)


func _build_simulation_sidebar() -> void:
	_sidebar = PanelContainer.new()
	_sidebar.name = "SimulationSidebar"
	_sidebar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sidebar.anchor_left = 1.0
	_sidebar.anchor_right = 1.0
	_sidebar.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_sidebar)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_sidebar.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var guide_heading := Label.new()
	guide_heading.text = "Mission Guide"
	column.add_child(guide_heading)
	var assistance := OptionButton.new()
	for option in ["Full guidance", "Reduced guidance", "Independent operation"]:
		assistance.add_item(option)
	assistance.item_selected.connect(func(level: int) -> void: guidance_changed.emit(level))
	column.add_child(assistance)
	var guide_scroll := ScrollContainer.new()
	guide_scroll.custom_minimum_size.y = 177
	guide_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(guide_scroll)
	_guide_text = Label.new()
	_guide_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_scroll.add_child(_guide_text)
	_connect_button = _add_button(column, "ConnectButton", tr("UI_CONNECT"), func() -> void: connect_requested.emit())
	var heading := Label.new()
	heading.name = "SimulationSectionTitle"
	heading.text = tr("DESIGN_SIMULATION_PANEL")
	heading.add_theme_font_size_override("font_size", 16)
	column.add_child(heading)
	var separator := HSeparator.new()
	column.add_child(separator)
	var scroll := ScrollContainer.new()
	scroll.name = "SimulationSidebarScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var mission_heading := _section_heading(body, "DESIGN_MISSION_SECTION")
	mission_heading.name = "MissionSectionTitle"
	_mission_label = _add_status_line(body, "MissionStatus", "%s: —" % tr("UI_MISSION_STATUS"))
	var metrics := GridContainer.new()
	metrics.name = "MissionMetrics"
	metrics.columns = 2
	metrics.add_theme_constant_override("h_separation", 8)
	metrics.add_theme_constant_override("v_separation", 8)
	body.add_child(metrics)
	_time_label = _add_metric_card(metrics, "SimulationTime", tr("UI_TIME"), "%s: —" % tr("UI_TIME"))
	_status_label = _add_metric_card(metrics, "SimulationStatus", tr("UI_STATUS"), "%s: —" % tr("UI_STATUS"))
	_scale_label = _add_metric_card(metrics, "TimeScaleValue", tr("UI_SCALE"), "%s: —" % tr("UI_SCALE"))
	_pending_label = _add_metric_card(metrics, "PendingEventsValue", tr("UI_PENDING"), "%s: —" % tr("UI_PENDING"))
	_next_event_label = _add_status_line(body, "NextEventStatus", "%s: —" % tr("UI_NEXT_EVENT"))
	_command_label = _add_status_line(body, "CurrentCommandStatus", tr("UI_COMMAND_NONE"))
	var actions_heading := _section_heading(body, "DESIGN_SIMULATION_ACTIONS")
	actions_heading.name = "SimulationActionsTitle"
	var action_grid := GridContainer.new()
	action_grid.name = "SimulationActions"
	action_grid.columns = 2
	action_grid.add_theme_constant_override("h_separation", 6)
	action_grid.add_theme_constant_override("v_separation", 6)
	body.add_child(action_grid)
	_pause_button = _add_button(action_grid, "PauseButton", tr("UI_PAUSE"), func() -> void: pause_requested.emit())
	_resume_button = _add_button(action_grid, "ResumeButton", tr("UI_RESUME"), func() -> void: resume_requested.emit())
	_step_button = _add_button(body, "NextEventButton", tr("UI_STEP"), func() -> void: step_requested.emit())
	var scale_row := HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 6)
	body.add_child(scale_row)
	_speed_selector = OptionButton.new()
	_speed_selector.name = "TimeScalePresets"
	_speed_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for factor in [1.0, 10.0, 100.0, 1000.0, 10000.0]:
		_speed_selector.add_item("×%s" % str(int(factor)))
		_speed_selector.set_item_metadata(_speed_selector.item_count - 1, factor)
	_speed_selector.item_selected.connect(_on_speed_selected)
	_speed_selector.tooltip_text = tr("UI_SCALE")
	scale_row.add_child(_speed_selector)
	_custom_scale = SpinBox.new()
	_custom_scale.name = "CustomTimeScale"
	_custom_scale.min_value = 0.01
	_custom_scale.max_value = 10000.0
	_custom_scale.step = 0.01
	_custom_scale.value = 1.0
	_custom_scale.custom_minimum_size.x = 92.0
	_custom_scale.tooltip_text = tr("UI_CUSTOM_SCALE_TOOLTIP")
	scale_row.add_child(_custom_scale)
	_apply_scale_button = _add_button(body, "ApplyScaleButton", tr("UI_APPLY_SCALE"), func() -> void: speed_requested.emit(_custom_scale.value))
	var nav_heading := _section_heading(body, "DESIGN_NAVIGATION_SECTION")
	nav_heading.name = "NavigationSectionTitle"
	var navigation := GridContainer.new()
	navigation.name = "PanelNavigation"
	navigation.columns = 2
	navigation.add_theme_constant_override("h_separation", 6)
	navigation.add_theme_constant_override("v_separation", 6)
	body.add_child(navigation)
	_add_button(navigation, "TelemetryButton", tr("UI_TELEMETRY"), func() -> void: telemetry_requested.emit())
	_add_button(navigation, "TerminalButton", tr("UI_TERMINAL"), func() -> void: terminal_requested.emit())
	_add_button(navigation, "MissionButton", tr("MENU_MISSION_INFO"), func() -> void: mission_requested.emit())
	_add_button(navigation, "HelpButton", tr("MENU_HELP"), func() -> void: help_requested.emit())
	_add_button(navigation, "MenuButton", tr("MENU_TITLE"), func() -> void: menu_requested.emit())
	_message_label = _add_status_line(body, "OperationFeedback", "")
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.add_theme_color_override(
		"font_color", get_theme_color("warning", "MissionSemantic")
	)


func _build_interaction_prompt() -> void:
	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "InteractionPromptPanel"
	_prompt_panel.visible = false
	_prompt_panel.anchor_left = 0.025
	_prompt_panel.anchor_right = 0.36
	_prompt_panel.offset_top = 7.0
	_prompt_panel.offset_bottom = 33.0
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	_prompt_panel.add_child(margin)
	_hint_label = Label.new()
	_hint_label.name = "InteractionPrompt"
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.add_theme_font_size_override("font_size", 14)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_hint_label)


func _build_control_hints() -> void:
	var footer := PanelContainer.new()
	footer.name = "ControlHintsBar"
	footer.anchor_left = 0.02
	footer.anchor_right = 0.98
	footer.anchor_top = 1.0
	footer.anchor_bottom = 1.0
	footer.offset_top = -28.0
	footer.offset_bottom = -4.0
	footer.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(footer)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	footer.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)
	var label := Label.new()
	label.text = tr("DESIGN_CONTROLS_LABEL")
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color("62dceb"))
	row.add_child(label)
	_guide = Label.new()
	_guide.name = "CompactControlsGuide"
	_guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide.add_theme_font_size_override("font_size", 12)
	row.add_child(_guide)


func _layout_for_viewport() -> void:
	if not is_instance_valid(_sidebar):
		return
	var viewport_width := get_viewport_rect().size.x
	var sidebar_width := clampf(viewport_width * 0.24, 300.0, 400.0)
	# Keep metric labels and buttons inside the narrow sidebar at 720p.
	var compact_sidebar := sidebar_width < 360.0
	var grid_columns := 1 if compact_sidebar else 2
	var metrics := find_child("MissionMetrics", true, false) as GridContainer
	var actions := find_child("SimulationActions", true, false) as GridContainer
	var navigation := find_child("PanelNavigation", true, false) as GridContainer
	if metrics != null:
		metrics.columns = grid_columns
	if actions != null:
		actions.columns = grid_columns
	if navigation != null:
		navigation.columns = grid_columns
	_sidebar.offset_left = -sidebar_width - 24.0
	_sidebar.offset_right = -24.0
	_sidebar.offset_top = 116.0
	_sidebar.offset_bottom = -40.0
	_header.offset_left = -sidebar_width - 24.0
	_header.offset_right = -24.0
	_sidebar_toggle.visible = true
	_sidebar.visible = _sidebar_open_by_user
	_sidebar_toggle.text = tr("DESIGN_HIDE_PANEL") if _sidebar.visible else tr("DESIGN_SIMULATION_PANEL")
	_sidebar_toggle.tooltip_text = _sidebar_toggle.text


func _toggle_sidebar() -> void:
	_sidebar_open_by_user = not _sidebar_open_by_user
	_layout_for_viewport()


func set_mission_guide(mission_name: String, instructions: String) -> void:
	_guide_text.text = "%s\n\n%s" % [mission_name, instructions]
	var scroll := _guide_text.get_parent() as ScrollContainer
	scroll.scroll_vertical = 0


func _section_heading(parent: Node, translation_key: String) -> Label:
	var label := Label.new()
	label.text = tr(translation_key)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color("62dceb"))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _add_metric_card(parent: Node, node_name: String, caption: String, initial_value: String) -> Label:
	var card := PanelContainer.new()
	card.name = "%sCard" % node_name
	card.custom_minimum_size = Vector2(132.0, 68.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 9)
	margin.add_theme_constant_override("margin_right", 9)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 7)
	card.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	margin.add_child(column)
	var caption_label := Label.new()
	caption_label.text = caption.to_upper()
	caption_label.add_theme_font_size_override("font_size", 10)
	caption_label.add_theme_color_override("font_color", Color("94b3c4"))
	column.add_child(caption_label)
	var value := Label.new()
	value.name = node_name
	value.text = initial_value
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.add_theme_font_size_override("font_size", 14)
	column.add_child(value)
	return value


func _add_status_line(parent: Node, node_name: String, initial_value: String) -> Label:
	var panel := PanelContainer.new()
	panel.name = "%sPanel" % node_name
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	panel.add_child(margin)
	var label := Label.new()
	label.name = node_name
	label.text = initial_value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(label)
	return label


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
	button.custom_minimum_size.y = 40.0
	button.tooltip_text = text_value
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
	_guide.text = "%s %s %s %s — %s   |   %s — %s   |   %s — %s   |   %s — %s   |   %s — %s   |   %s — %s   |   %s — %s   |   %s — %s" % [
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
