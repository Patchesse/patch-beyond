extends Control
class_name MissionGameMenu

signal action_requested(action: String)
signal menu_visibility_changed(is_open: bool)

var current_view := ""
var _title: Label
var _status: Label
var _content: VBoxContainer
var _action_buttons: Dictionary = {}
var _capture_buttons: Dictionary = {}
var _mission_state: Dictionary = {}
var _confirmation: ConfirmationDialog
var _input_manager: PatchBeyondInputManager
var _api_client: PatchBeyondApiClient


func _ready() -> void:
	_input_manager = get_node("/root/InputManager") as PatchBeyondInputManager
	_api_client = get_node("/root/ApiClient") as PatchBeyondApiClient
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_shell()
	_input_manager.bindings_changed.connect(_refresh_control_buttons)
	_input_manager.binding_capture_changed.connect(_on_binding_capture_changed)


func open_view(view: String) -> void:
	var was_open := visible
	current_view = view
	visible = true
	_build_view()
	if not was_open:
		menu_visibility_changed.emit(true)


func close_menu() -> void:
	if not visible:
		return
	_input_manager.cancel_binding_capture()
	visible = false
	current_view = ""
	menu_visibility_changed.emit(false)


func set_mission_state(state: Dictionary) -> void:
	_mission_state = state.duplicate(true)
	if visible and current_view == "mission":
		_build_view()


func set_session_available(available: bool) -> void:
	if not _action_buttons.has("confirm_reset"):
		return
	var reset_button: Button = _action_buttons["confirm_reset"]
	reset_button.disabled = not available
	reset_button.tooltip_text = "" if available else tr("UI_CONNECT_REQUIRED")


func is_menu_open() -> bool:
	return visible


func _build_shell() -> void:
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0.01, 0.025, 0.06, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(580.0, 450.0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 22)
	column.add_child(_title)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	scroll.add_child(_content)
	var close_button := Button.new()
	close_button.name = "ResumeButton"
	close_button.text = tr("UI_RESUME")
	close_button.pressed.connect(func() -> void: _on_menu_action("resume"))
	column.add_child(close_button)
	_confirmation = ConfirmationDialog.new()
	_confirmation.name = "ResetConfirmation"
	_confirmation.dialog_text = tr("UI_RESET_CONFIRM_TEXT")
	_confirmation.confirmed.connect(func() -> void: action_requested.emit("reset_simulation"))
	add_child(_confirmation)


func _build_view() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_action_buttons.clear()
	_capture_buttons.clear()
	_status.text = ""
	match current_view:
		"menu":
			_build_main_menu()
		"help":
			_build_help()
		"controls":
			_build_controls()
		"settings":
			_build_settings()
		"mission":
			_build_mission_info()
		_:
			current_view = "menu"
			_build_main_menu()


func _build_main_menu() -> void:
	_title.text = tr("MENU_TITLE")
	_add_action_button(tr("UI_RESUME"), "resume")
	_add_action_button(tr("MENU_CONTROLS"), "controls")
	_add_action_button(tr("MENU_SETTINGS"), "settings")
	_add_action_button(tr("MENU_MISSION_INFO"), "mission")
	_add_action_button(tr("MENU_HELP"), "help")
	_add_action_button(tr("MENU_TERMINAL"), "terminal")
	_add_action_button(tr("MENU_TELEMETRY"), "telemetry")
	_add_action_button(tr("MENU_RESET"), "confirm_reset")
	_add_action_button(tr("MENU_QUIT"), "quit")
	set_session_available(_api_client.has_session() and _api_client.connection_status == "connected")


func _build_help() -> void:
	_title.text = tr("HELP_TITLE")
	_add_label(tr("HELP_MOVEMENT"))
	_add_label(tr("HELP_INTERACTION"))
	_add_label(tr("HELP_PANELS"))
	_add_label(tr("HELP_MOUSE"))
	_add_label(tr("HELP_SCIENCE"))
	_add_label(tr("HELP_CONTROLS_TITLE"))
	for action in _input_manager.DEFAULT_BINDINGS:
		_add_label("%s — %s" % [tr("CONTROL_" + str(action).to_upper()), _input_manager.get_binding_text(action)])
	_add_action_button(tr("MENU_BACK"), "menu")


func _build_controls() -> void:
	_title.text = tr("CONTROLS_TITLE")
	_add_label(tr("CONTROLS_INSTRUCTIONS"))
	for action in _input_manager.DEFAULT_BINDINGS:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_content.add_child(row)
		var label := Label.new()
		label.text = tr("CONTROL_" + str(action).to_upper())
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var button := Button.new()
		button.name = "Rebind_%s" % action
		button.custom_minimum_size.x = 190.0
		button.text = _input_manager.get_binding_text(action)
		button.pressed.connect(_input_manager.request_binding.bind(action))
		row.add_child(button)
		_capture_buttons[action] = button
	_add_action_button(tr("CONTROLS_RESTORE"), "restore_bindings")
	_add_action_button(tr("MENU_BACK"), "menu")


func _build_settings() -> void:
	_title.text = tr("SETTINGS_TITLE")
	_add_label(tr("SETTINGS_RESOLUTION"))
	var resolution := OptionButton.new()
	resolution.name = "ResolutionSelector"
	for size in _input_manager.RESOLUTIONS:
		resolution.add_item("%d × %d" % [size.x, size.y])
	resolution.select(clampi(_input_manager.get_resolution_index(), 0, resolution.item_count - 1))
	resolution.item_selected.connect(_input_manager.set_display_resolution)
	_content.add_child(resolution)
	_add_label(tr("SETTINGS_WINDOW_MODE"))
	var mode := OptionButton.new()
	mode.name = "WindowModeSelector"
	mode.add_item(tr("SETTINGS_WINDOWED"))
	mode.add_item(tr("SETTINGS_FULLSCREEN"))
	mode.select(1 if _input_manager.is_fullscreen() else 0)
	mode.item_selected.connect(func(index: int) -> void: _input_manager.set_display_mode(index == 1))
	_content.add_child(mode)
	_add_label(tr("SETTINGS_UI_SCALE"))
	var scale := HSlider.new()
	scale.name = "UIScaleSlider"
	scale.min_value = 0.8
	scale.max_value = 1.5
	scale.step = 0.1
	scale.value = _input_manager.get_ui_scale()
	scale.value_changed.connect(_input_manager.set_ui_scale)
	_content.add_child(scale)
	_add_action_button(tr("MENU_BACK"), "menu")


func _build_mission_info() -> void:
	_title.text = tr("MISSION_INFO_TITLE")
	var simulation: Dictionary = _mission_state.get("simulation", {})
	var spacecraft: Dictionary = _mission_state.get("spacecraft", {})
	_add_label(tr("MISSION_INFO_DESCRIPTION"))
	_add_label("%s: %s" % [tr("UI_API_STATUS"), tr("UI_API_CONNECTED") if _api_client.has_session() else tr("UI_API_DISCONNECTED")])
	_add_label("%s: %s" % [tr("UI_STATUS"), str(simulation.get("status", tr("UI_UNKNOWN")))])
	_add_label("%s: %s" % [tr("UI_TIME"), str(simulation.get("current_time_s", tr("UI_UNKNOWN")))])
	_add_label("%s: %s" % [tr("UI_MISSION_STATUS"), str(spacecraft.get("operational_status", tr("UI_UNKNOWN")))])
	_add_label(tr("UI_SIMULATED_ONLY"))
	_add_action_button(tr("MENU_BACK"), "menu")


func _add_action_button(text_value: String, action: String) -> Button:
	var button := Button.new()
	button.name = "MenuAction_%s" % action
	button.text = text_value
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(_on_menu_action.bind(action))
	_content.add_child(button)
	_action_buttons[action] = button
	return button


func _add_label(text_value: String) -> Label:
	var label := Label.new()
	label.text = text_value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(label)
	return label


func _on_menu_action(action: String) -> void:
	match action:
		"resume":
			close_menu()
		"menu", "controls", "settings", "mission", "help":
			open_view(action)
		"confirm_reset":
			_confirmation.popup_centered()
		"restore_bindings":
			_input_manager.restore_default_bindings()
			_status.text = tr("CONTROLS_RESTORED")
		"quit":
			action_requested.emit(action)
		_:
			action_requested.emit(action)


func _on_binding_capture_changed(action: String, active: bool, message: String) -> void:
	_status.text = "%s: %s" % [tr("CONTROL_" + action.to_upper()), tr("CONTROLS_PRESS_KEY") if active else tr("CONTROLS_CAPTURE_RESULT")] if active else message
	_refresh_control_buttons()


func _refresh_control_buttons() -> void:
	for action in _capture_buttons:
		var button: Button = _capture_buttons[action]
		button.text = _input_manager.get_binding_text(action)
