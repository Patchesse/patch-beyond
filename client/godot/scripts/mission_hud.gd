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
signal mission_help_requested
signal notebook_requested
signal restart_requested
signal simulation_details_visibility_changed(is_open: bool)

var _input_manager: PatchBeyondInputManager
var _api_label: Label
var _mission_label: Label
var _mission_title_label: Label
var _objective_label: Label
var _destination_label: Label
var _objective_action: Label
var _progress_label: Label
var _optional_progress_label: Label
var _progress_bar: ProgressBar
var _time_label: Label
var _status_label: Label
var _scale_label: Label
var _pending_label: Label
var _next_event_label: Label
var _simulation_details_clock: Label
var _hint_label: Label
var _message_label: Label
var _command_label: Label
var _guide: Label
var _quick_buttons: Dictionary = {}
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
var _show_all_controls := false
var _sidebar_open_by_user := true
var _simulation_details_visible := false
var _simulation_details: Control
var _simulation_details_dialog: Control
var _simulation_details_close: Button
var _simulation_details_toggle: Button
var _hint_key_label: Label
var _hint_action_label: Label
var _hint_target_position := Vector2(-1.0, -1.0)
var _guide_text: Label
var _connect_button: Button
signal guidance_changed(level: int)


func _ready() -> void:
	_input_manager = get_node("/root/InputManager") as PatchBeyondInputManager
	_build_interface()
	_input_manager.bindings_changed.connect(_refresh_guide)
	_input_manager.control_hints_changed.connect(_on_control_hint_preference_changed)
	_show_all_controls = _input_manager.get_show_control_hints()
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
	_simulation_details_clock.text = "%s: %.3f s · %s: %s" % [
		tr("UI_TIME"),
		float(simulation.get("current_time_s", 0.0)),
		tr("UI_STATUS"),
		tr("UI_PAUSED") if _is_paused else tr("UI_RUNNING"),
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


func set_interaction_hint(prompt: String = "", target_position := Vector2(-1.0, -1.0)) -> void:
	if not is_instance_valid(_hint_label):
		return
	_prompt_panel.visible = not prompt.is_empty()
	_hint_target_position = target_position
	if prompt.is_empty():
		_hint_key_label.text = ""
		_hint_action_label.text = ""
		return
	var delimiter := prompt.find("]")
	if delimiter > 0:
		_hint_key_label.text = prompt.substr(1, delimiter - 1)
		_hint_action_label.text = prompt.substr(delimiter + 1).strip_edges()
	else:
		_hint_key_label.text = "E"
		_hint_action_label.text = prompt
	call_deferred("_position_interaction_prompt")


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
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	_sidebar.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	margin.add_child(column)
	_mission_title_label = Label.new()
	_mission_title_label.name = "MissionTitle"
	_mission_title_label.text = "Mission 00"
	_mission_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_title_label.add_theme_font_size_override("font_size", 16)
	_mission_title_label.add_theme_color_override("font_color", Color("62dceb"))
	column.add_child(_mission_title_label)
	var guide_heading := Label.new()
	guide_heading.text = "Current objective"
	column.add_child(guide_heading)
	_objective_label = Label.new()
	_objective_label.name = "CurrentObjective"
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_label.add_theme_font_size_override("font_size", 17)
	column.add_child(_objective_label)
	_destination_label = Label.new()
	_destination_label.name = "MissionDestination"
	_destination_label.add_theme_font_size_override("font_size", 13)
	_destination_label.add_theme_color_override("font_color", Color("94b3c4"))
	column.add_child(_destination_label)
	_progress_bar = ProgressBar.new()
	_progress_bar.name = "MissionProgressBar"
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size.y = 12
	column.add_child(_progress_bar)
	_progress_label = Label.new()
	_progress_label.name = "RequiredObjectiveProgress"
	_progress_label.add_theme_color_override("font_color", Color("a1e870"))
	column.add_child(_progress_label)
	_optional_progress_label = Label.new()
	_optional_progress_label.name = "OptionalObjectiveProgress"
	_optional_progress_label.add_theme_font_size_override("font_size", 12)
	_optional_progress_label.add_theme_color_override("font_color", Color("94b3c4"))
	column.add_child(_optional_progress_label)
	_objective_action = Label.new()
	_objective_action.name = "ImmediateMissionAction"
	_objective_action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_action.add_theme_color_override("font_color", Color("62dceb"))
	column.add_child(_objective_action)
	var details_button := _add_button(column, "MissionDetailsButton", "Mission Details", func() -> void: mission_requested.emit())
	details_button.custom_minimum_size.y = 32
	var need_help := _add_button(column, "NeedHelpButton", "Need Help?", func() -> void: mission_help_requested.emit())
	need_help.custom_minimum_size.y = 30
	var assistance := OptionButton.new()
	assistance.name = "GuidanceLevel"
	assistance.custom_minimum_size.y = 32
	for option in ["Full guidance", "Reduced guidance", "Independent operation"]:
		assistance.add_item(option)
	assistance.item_selected.connect(func(level: int) -> void: guidance_changed.emit(level))
	column.add_child(assistance)
	_connect_button = _add_button(column, "ConnectButton", tr("UI_CONNECT"), func() -> void: connect_requested.emit())
	_connect_button.custom_minimum_size.y = 34
	var clock_summary := HBoxContainer.new()
	clock_summary.name = "ClockSummary"
	clock_summary.add_theme_constant_override("separation", 8)
	column.add_child(clock_summary)
	_time_label = _add_status_line(clock_summary, "SimulationTime", "%s: —" % tr("UI_TIME"))
	_status_label = _add_status_line(clock_summary, "SimulationStatus", "%s: —" % tr("UI_STATUS"))
	var details_toggle := _add_button(column, "SimulationDetailsToggle", "Simulation data and controls  +", _toggle_simulation_details)
	details_toggle.custom_minimum_size.y = 32
	_simulation_details_toggle = details_toggle
	_build_simulation_details_container()
	var scroll := ScrollContainer.new()
	scroll.name = "SimulationDetailsScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 480.0
	_simulation_details_dialog.get_node("SimulationDetailsPanel/Margin/Column").add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	_simulation_details = body
	var mission_heading := _section_heading(body, "DESIGN_MISSION_SECTION")
	mission_heading.name = "MissionSectionTitle"
	_simulation_details_clock = _add_status_line(body, "SimulationDetailsClock", "%s: — · %s: —" % [tr("UI_TIME"), tr("UI_STATUS")])
	_mission_label = _add_status_line(body, "MissionStatus", "%s: —" % tr("UI_MISSION_STATUS"))
	var metrics := GridContainer.new()
	metrics.name = "MissionMetrics"
	metrics.columns = 2
	metrics.add_theme_constant_override("h_separation", 8)
	metrics.add_theme_constant_override("v_separation", 8)
	body.add_child(metrics)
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


func _build_simulation_details_container() -> void:
	_simulation_details_dialog = Control.new()
	_simulation_details_dialog.name = "SimulationDetailsDialog"
	_simulation_details_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_simulation_details_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	_simulation_details_dialog.z_index = 50
	_simulation_details_dialog.visible = false
	add_child(_simulation_details_dialog)
	var shade := ColorRect.new()
	shade.name = "SimulationDetailsShade"
	shade.color = Color(0.015, 0.025, 0.04, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_simulation_details_dialog.add_child(shade)
	var panel := PanelContainer.new()
	panel.name = "SimulationDetailsPanel"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -380.0
	panel.offset_right = 380.0
	panel.offset_top = -310.0
	panel.offset_bottom = 310.0
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_simulation_details_dialog.add_child(panel)
	var margin := MarginContainer.new()
	margin.name = "Margin"
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "SIMULATION DATA AND CONTROLS"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("62dceb"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_simulation_details_close = _add_button(header, "CloseSimulationDetailsButton", "Close", close_simulation_details)
	_simulation_details_close.custom_minimum_size = Vector2(100.0, 38.0)


func _build_interaction_prompt() -> void:
	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "InteractionPromptPanel"
	_prompt_panel.visible = false
	_prompt_panel.anchor_left = 0.0
	_prompt_panel.anchor_right = 0.0
	_prompt_panel.anchor_top = 0.0
	_prompt_panel.anchor_bottom = 0.0
	_prompt_panel.custom_minimum_size = Vector2(120.0, 36.0)
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 8)
	_prompt_panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)
	var keycap := PanelContainer.new()
	keycap.name = "InteractionPromptKeycap"
	keycap.custom_minimum_size = Vector2(34.0, 34.0)
	keycap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	keycap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var keycap_style := StyleBoxFlat.new()
	keycap_style.bg_color = Color("141f22")
	keycap_style.border_color = Color("62dceb")
	for side in ["left", "right", "top", "bottom"]:
		keycap_style.set("border_width_" + side, 1)
		keycap_style.set("corner_radius_" + side, 4)
	keycap.add_theme_stylebox_override("panel", keycap_style)
	keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(keycap)
	_hint_key_label = Label.new()
	_hint_key_label.name = "InteractionPromptKey"
	_hint_key_label.add_theme_font_size_override("font_size", 13)
	_hint_key_label.add_theme_color_override("font_color", Color("62dceb"))
	_hint_key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keycap.add_child(_hint_key_label)
	_hint_label = Label.new()
	_hint_label.name = "InteractionPrompt"
	_hint_action_label = _hint_label
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_hint_label)
	call_deferred("_position_interaction_prompt")


func _position_interaction_prompt() -> void:
	if not is_instance_valid(_prompt_panel) or not _prompt_panel.visible:
		return
	var viewport_size := get_viewport_rect().size
	var minimum := _prompt_panel.get_combined_minimum_size()
	_prompt_panel.size = minimum
	if _hint_target_position.x < 0.0:
		_prompt_panel.position = Vector2(20.0, 105.0)
		return
	var x := clampf(_hint_target_position.x - minimum.x * 0.5, 12.0, maxf(12.0, viewport_size.x - minimum.x - 12.0))
	var y := _hint_target_position.y - minimum.y - 26.0
	if y < 12.0:
		y = _hint_target_position.y + 26.0
	_prompt_panel.position = Vector2(x, clampf(y, 12.0, maxf(12.0, viewport_size.y - minimum.y - 12.0)))


func _build_control_hints() -> void:
	var footer := PanelContainer.new()
	footer.name = "ControlHintsBar"
	footer.anchor_left = 0.02
	footer.anchor_right = 0.98
	footer.anchor_top = 1.0
	footer.anchor_bottom = 1.0
	footer.offset_top = -62.0
	footer.offset_bottom = -5.0
	footer.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(footer)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 2)
	margin.add_theme_constant_override("margin_bottom", 2)
	footer.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 2)
	margin.add_child(rows)
	var character_row := HBoxContainer.new()
	character_row.add_theme_constant_override("separation", 8)
	rows.add_child(character_row)
	var label := Label.new()
	label.text = "CHARACTER"
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color("62dceb"))
	character_row.add_child(label)
	_guide = Label.new()
	_guide.name = "CompactControlsGuide"
	_guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide.add_theme_font_size_override("font_size", 10)
	character_row.add_child(_guide)
	var access_row := HBoxContainer.new()
	access_row.name = "QuickAccessControls"
	access_row.add_theme_constant_override("separation", 5)
	rows.add_child(access_row)
	var access_label := Label.new()
	access_label.text = "QUICK ACCESS"
	access_label.add_theme_font_size_override("font_size", 10)
	access_label.add_theme_color_override("font_color", Color("eac16c"))
	access_row.add_child(access_label)
	_add_quick_access(access_row, "HelpQuickAccess", "open_help", "Help", func() -> void: help_requested.emit())
	_add_quick_access(access_row, "MissionQuickAccess", "open_mission", "Mission", func() -> void: mission_requested.emit())
	_add_quick_access(access_row, "TelemetryQuickAccess", "open_telemetry", "Telemetry", func() -> void: telemetry_requested.emit())
	_add_quick_access(access_row, "TerminalQuickAccess", "open_terminal", "Terminal", func() -> void: terminal_requested.emit())
	_add_quick_access(access_row, "NotebookQuickAccess", "open_notebook", "Notebook", func() -> void: notebook_requested.emit())
	_add_quick_access(access_row, "ClockQuickAccess", "toggle_simulation_pause", "Clock", _toggle_clock)
	var next_event := _add_button(access_row, "NextEventQuickAccess", "Next Event", func() -> void: step_requested.emit())
	next_event.custom_minimum_size = Vector2(88.0, 24.0)
	next_event.add_theme_font_size_override("font_size", 10)
	_quick_buttons["next_event"] = next_event
	var restart := _add_button(access_row, "RestartMissionQuickAccess", "Restart", func() -> void: restart_requested.emit())
	restart.custom_minimum_size = Vector2(76.0, 24.0)
	restart.add_theme_font_size_override("font_size", 10)
	restart.tooltip_text = "Restart Mission · Python session and mission progress"
	_add_quick_access(access_row, "MenuQuickAccess", "open_menu", "Menu", func() -> void: menu_requested.emit())


func _add_quick_access(parent: Control, node_name: String, action: String, caption: String, callback: Callable) -> void:
	var button := _add_button(parent, node_name, "", callback)
	button.custom_minimum_size = Vector2(75.0, 24.0)
	button.add_theme_font_size_override("font_size", 10)
	_quick_buttons[action] = button


func _toggle_clock() -> void:
	if _is_paused:
		resume_requested.emit()
	else:
		pause_requested.emit()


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
	_sidebar.offset_bottom = -86.0
	_header.offset_left = -sidebar_width - 24.0
	_header.offset_right = -24.0
	_sidebar_toggle.visible = true
	_sidebar.visible = _sidebar_open_by_user
	_sidebar_toggle.text = tr("DESIGN_HIDE_PANEL") if _sidebar.visible else tr("DESIGN_SIMULATION_PANEL")
	_sidebar_toggle.tooltip_text = _sidebar_toggle.text
	call_deferred("_position_interaction_prompt")


func _toggle_sidebar() -> void:
	_sidebar_open_by_user = not _sidebar_open_by_user
	_layout_for_viewport()


func _toggle_simulation_details() -> void:
	if _simulation_details_visible:
		close_simulation_details()
		return
	_simulation_details_visible = true
	_simulation_details_dialog.show()
	_simulation_details_toggle.text = "Simulation data and controls  −"
	_simulation_details_visibility_changed()
	_simulation_details_close.grab_focus()


func close_simulation_details() -> void:
	if not _simulation_details_visible:
		return
	_simulation_details_visible = false
	_simulation_details_dialog.hide()
	_simulation_details_toggle.text = "Simulation data and controls  +"
	simulation_details_visibility_changed.emit(false)
	_simulation_details_toggle.grab_focus()


func is_simulation_details_open() -> bool:
	return _simulation_details_visible


func _simulation_details_visibility_changed() -> void:
	simulation_details_visibility_changed.emit(_simulation_details_visible)


func set_mission_progress(summary: Dictionary, instructions: String) -> void:
	_mission_title_label.text = str(summary.get("mission_title", "Mission 00 — Establishing Contact"))
	_objective_label.text = str(summary.get("current_objective", "Connect to begin the mission."))
	var destination := str(summary.get("current_station", ""))
	_destination_label.text = "Destination · %s" % destination if not destination.is_empty() else ""
	var action := instructions
	if summary.get("current_event", "") in ["mission_start", "door_open", "com_open"]:
		action = "[%s] %s" % [_input_manager.get_binding_text("interact"), action]
	_objective_action.text = action
	_objective_action.max_lines_visible = 2
	var completed := int(summary.get("required_completed", 0))
	var total := int(summary.get("required_total", 0))
	_progress_bar.max_value = maxi(total, 1)
	_progress_bar.value = completed
	_progress_label.text = "%d/%d required objectives" % [completed, total]
	_optional_progress_label.text = "Optional · %d/%d" % [int(summary.get("optional_completed", 0)), int(summary.get("optional_total", 0))]
	_optional_progress_label.visible = int(summary.get("optional_total", 0)) > 0
	if str(summary.get("mission_status", "")) == "completed":
		_objective_label.text = "Mission complete"
		_objective_action.text = "Review your results at MCC-01."
		_progress_bar.value = _progress_bar.max_value


func _on_control_hint_preference_changed(enabled: bool) -> void:
	_show_all_controls = enabled
	_refresh_guide()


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
	var quick_step := _quick_buttons.get("next_event") as Button
	if quick_step != null:
		quick_step.disabled = not _has_session or _pending_events <= 0 or _busy
		quick_step.tooltip_text = _step_button.tooltip_text
	var quick_clock := _quick_buttons.get("toggle_simulation_pause") as Button
	if quick_clock != null:
		quick_clock.disabled = not _has_session or _busy
		quick_clock.tooltip_text = "Resume the Python simulation clock" if _is_paused else "Pause the Python simulation clock"
	var restart := find_child("RestartMissionQuickAccess", true, false) as Button
	if restart != null:
		restart.disabled = not _has_session or _busy
		restart.tooltip_text = tr("UI_CONNECT_REQUIRED") if not _has_session else "Restart Mission · Python session and mission progress"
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
	_guide.text = "Move WASD / Arrows (%s · %s · %s · %s)  ·  Run %s  ·  Crouch %s  ·  Jump %s  ·  Interact %s  ·  Menu %s" % [
		_input_manager.get_binding_text("move_up"),
		_input_manager.get_binding_text("move_left"),
		_input_manager.get_binding_text("move_down"),
		_input_manager.get_binding_text("move_right"),
		_input_manager.get_binding_text("sprint"),
		_input_manager.get_binding_text("crouch"),
		_input_manager.get_binding_text("jump"),
		_input_manager.get_binding_text("interact"),
		_input_manager.get_binding_text("open_menu"),
	]
	_guide.visible = _controls_guide_visible or _show_all_controls
	for action in ["open_help", "open_mission", "open_telemetry", "open_terminal", "open_notebook", "toggle_simulation_pause", "open_menu"]:
		var button := _quick_buttons.get(action) as Button
		if button == null:
			continue
		var captions := {
			"open_help": "Help", "open_mission": "Mission", "open_telemetry": "Telemetry",
			"open_terminal": "Terminal", "open_notebook": "Notebook",
			"toggle_simulation_pause": "Clock", "open_menu": "Menu",
		}
		button.text = "%s %s" % [_input_manager.get_binding_text(action), captions[action]]


func _on_speed_selected(index: int) -> void:
	var factor: Variant = _speed_selector.get_item_metadata(index)
	if factor is float or factor is int:
		speed_requested.emit(float(factor))
