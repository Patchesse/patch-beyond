extends Control
class_name MissionGameMenu

signal action_requested(action: String)
signal menu_visibility_changed(is_open: bool)
signal restart_confirmation_requested(kind: String)
signal restart_confirmation_cancelled(kind: String)

var current_view := ""
var _title: Label
var _status: Label
var _content: VBoxContainer
var _panel: PanelContainer
var _action_buttons: Dictionary = {}
var _capture_buttons: Dictionary = {}
var _mission_state: Dictionary = {}
var _mission_summary: Dictionary = {}
var _mission_details := ""
var _mission_help_text := ""
var _confirmation: Control
var _confirm_reset_button: Button
var _cancel_reset_button: Button
var _confirmation_title: Label
var _confirmation_description: Label
var _pending_restart_kind := "mission"
var _back_to_game: Button
var _input_manager: PatchBeyondInputManager
var _api_client: PatchBeyondApiClient
var _tutorial_lesson_selector: OptionButton
var _tutorial_lesson_index := 0
var _launch_menu := false


func _ready() -> void:
	_input_manager = get_node("/root/InputManager") as PatchBeyondInputManager
	_api_client = get_node("/root/ApiClient") as PatchBeyondApiClient
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_shell()
	get_viewport().size_changed.connect(_sync_panel_size)
	_sync_panel_size()
	_input_manager.bindings_changed.connect(_refresh_control_buttons)
	_input_manager.binding_capture_changed.connect(_on_binding_capture_changed)


func open_view(view: String) -> void:
	_launch_menu = false
	_display_view(view)


func open_launch_menu() -> void:
	_launch_menu = true
	_display_view("menu")


func _display_view(view: String) -> void:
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
	close_reset_confirmation()
	visible = false
	current_view = ""
	menu_visibility_changed.emit(false)


func set_mission_state(state: Dictionary) -> void:
	_mission_state = state.duplicate(true)
	if visible and current_view == "mission":
		_build_view()


func set_mission_summary(summary: Dictionary, details: String) -> void:
	_mission_summary = summary.duplicate(true)
	_mission_details = details
	if visible and current_view in ["mission", "mission_complete"]:
		_build_view()


func open_mission_complete(summary: Dictionary) -> void:
	_mission_summary = summary.duplicate(true)
	open_view("mission_complete")


func open_mission_help(help_text: String) -> void:
	_mission_help_text = help_text
	open_view("mission_help")


func request_reset_confirmation() -> void:
	request_restart_confirmation("mission")


func request_restart_confirmation(kind: String) -> void:
	if not visible:
		open_view("menu")
	_pending_restart_kind = kind if kind in ["mission", "training", "start_over"] else "mission"
	match _pending_restart_kind:
		"training":
			_confirmation_title.text = "Restart Training?"
			_confirmation_description.text = "This clears tutorial lesson progress and returns to the tutorial welcome screen. Your active mission, Python session, notebook entries, controls, and display settings are kept."
			_confirm_reset_button.text = "Restart Training"
		"start_over":
			_confirmation_title.text = "Start Over?"
			_confirmation_description.text = "This resets tutorial progress and, when connected, the Python session, virtual clock, commands, telemetry, mission progress, and Patchesse's position. Notebook entries and preferences are kept."
			_confirm_reset_button.text = "Start Over"
		_:
			_confirmation_title.text = "Restart Mission?"
			_confirmation_description.text = "Restart Mission will reset the active Python session, virtual clock, command history, telemetry, mission progress, and Patchesse's starting position. Notebook entries, controls, and display preferences are kept."
			_confirm_reset_button.text = "Restart Mission"
	restart_confirmation_requested.emit(_pending_restart_kind)
	_confirmation.visible = true
	_cancel_reset_button.grab_focus()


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
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	center.add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	_panel.add_child(margin)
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
	_back_to_game = Button.new()
	_back_to_game.text = tr("UI_BACK_TO_GAME")
	_back_to_game.custom_minimum_size.y = 40.0
	_back_to_game.pressed.connect(close_menu)
	column.add_child(_back_to_game)
	_build_reset_confirmation()


func _build_reset_confirmation() -> void:
	_confirmation = Control.new()
	_confirmation.name = "ResetConfirmation"
	_confirmation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirmation.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirmation.visible = false
	add_child(_confirmation)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.025, 0.06, 0.82)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirmation.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirmation.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "ResetConfirmationPanel"
	panel.custom_minimum_size = Vector2(520.0, 220.0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var title := Label.new()
	title.text = "Restart Mission?"
	title.add_theme_font_size_override("font_size", 20)
	column.add_child(title)
	_confirmation_title = title
	var description := Label.new()
	description.text = "Restart Mission will reset the active Python session, virtual clock, command history, telemetry, mission progress, and Patchesse's starting position. Notebook entries, controls, and display preferences are kept."
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.y = 54.0
	column.add_child(description)
	_confirmation_description = description
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	column.add_child(actions)
	_confirm_reset_button = Button.new()
	_confirm_reset_button.name = "ConfirmResetButton"
	_confirm_reset_button.text = tr("UI_CONFIRM_RESET")
	_confirm_reset_button.custom_minimum_size = Vector2(0.0, 44.0)
	_confirm_reset_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_reset_button.pressed.connect(_confirm_reset)
	actions.add_child(_confirm_reset_button)
	_cancel_reset_button = Button.new()
	_cancel_reset_button.name = "CancelResetButton"
	_cancel_reset_button.text = tr("UI_CANCEL")
	_cancel_reset_button.custom_minimum_size = Vector2(0.0, 44.0)
	_cancel_reset_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cancel_reset_button.pressed.connect(close_reset_confirmation)
	actions.add_child(_cancel_reset_button)


func _confirm_reset() -> void:
	var action := "reset_simulation"
	if _pending_restart_kind == "training":
		action = "restart_training"
	elif _pending_restart_kind == "start_over":
		action = "start_over"
	close_reset_confirmation(false)
	action_requested.emit(action)


func close_reset_confirmation(cancelled := true) -> void:
	if not is_instance_valid(_confirmation) or not _confirmation.visible:
		return
	_confirmation.visible = false
	if cancelled:
		restart_confirmation_cancelled.emit(_pending_restart_kind)


func is_reset_confirmation_open() -> bool:
	return is_instance_valid(_confirmation) and _confirmation.visible


func _sync_panel_size() -> void:
	if not is_instance_valid(_panel):
		return
	var viewport_size := get_viewport_rect().size
	_panel.custom_minimum_size = Vector2(
		clampf(viewport_size.x * 0.66, 560.0, 1040.0),
		clampf(viewport_size.y * 0.78, 440.0, 840.0),
	)


func _build_view() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_action_buttons.clear()
	_capture_buttons.clear()
	_status.text = ""
	_back_to_game.visible = current_view not in ["menu", "mission_complete"]
	match current_view:
		"menu":
			_build_main_menu()
		"help":
			_build_help()
		"mission_help":
			_build_mission_help()
		"controls":
			_build_controls()
		"settings":
			_build_settings()
		"mission":
			_build_mission_info()
		"mission_complete":
			_build_mission_complete()
		_:
			current_view = "menu"
			_build_main_menu()


func _build_main_menu() -> void:
	_title.text = tr("MENU_TITLE")
	var mission_status := str(_mission_summary.get("mission_status", "not_started"))
	if mission_status == "active":
		_add_action_button("Continue Mission", "resume")
	elif not _launch_menu:
		_add_action_button(tr("UI_BACK_TO_GAME"), "resume")
	_add_action_button("Start Tutorial", "tutorial")
	_add_action_button("Start Training Mission", "start_training_mission")
	_add_action_button(tr("MENU_CONTROLS"), "controls")
	_add_action_button(tr("MENU_SETTINGS"), "settings")
	_add_action_button(tr("MENU_MISSION_INFO"), "mission")
	_add_action_button("Operations Notebook", "notebook")
	_add_action_button(tr("MENU_HELP"), "help")
	_add_action_button("Restart Mission", "confirm_reset")
	_add_action_button("Restart Training", "restart_training")
	_add_action_button("Start Over", "start_over")
	_add_action_button(tr("MENU_QUIT"), "quit")
	set_session_available(_api_client.has_session() and _api_client.connection_status == "connected")


func _build_help() -> void:
	_title.text = tr("HELP_TITLE")
	_add_help_category("Movement", tr("HELP_MOVEMENT"))
	_add_help_category("Interaction", tr("HELP_INTERACTION"))
	_add_help_category("Computers", tr("HELP_PANELS"))
	_add_help_category("Scientific commands", tr("HELP_SCIENCE"))
	_add_help_category("Simulation time", "Pause, Resume, and Next Event control the Python virtual clock. They do not pause Patchesse's movement.")
	_add_help_category("Mission objectives", "The sidebar shows the current required objective. Mission Details lists completed, current, and optional objectives separately.")
	_add_help_category("Operations Notebook", "Press %s or select Notebook in the bottom bar or menu. Save command syntax, mission guidance, tutorial lessons, station references, and science notes; entries persist on this computer." % _input_manager.get_binding_text("open_notebook"))
	_add_action_button("Open Operations Notebook", "notebook")
	_add_action_button("Start or replay tutorial", "tutorial")
	var lesson_row := HBoxContainer.new()
	_content.add_child(lesson_row)
	_tutorial_lesson_selector = OptionButton.new()
	_tutorial_lesson_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for lesson in ["Movement", "Start the mission", "Sprint", "Crouch", "Jump", "Interaction", "Computer operation", "Virtual commands", "Simulation controls", "Telemetry", "Operations Notebook", "Restart safely"]:
		_tutorial_lesson_selector.add_item("Review · " + lesson)
	_tutorial_lesson_selector.item_selected.connect(func(index: int) -> void: _tutorial_lesson_index = index)
	lesson_row.add_child(_tutorial_lesson_selector)
	var lesson_button := Button.new()
	lesson_button.text = "Review lesson"
	lesson_button.pressed.connect(func() -> void: _on_menu_action("tutorial_lesson"))
	lesson_row.add_child(lesson_button)
	_add_action_button("Review controls", "controls")
	_add_action_button(tr("MENU_BACK"), "menu")


func _build_mission_help() -> void:
	_title.text = "Need Help? · Current Mission Objective"
	_add_label(_mission_help_text if not _mission_help_text.is_empty() else "Mission guidance is not available until a required objective is active.")
	_add_action_button("Mission Details", "mission")
	_add_action_button("Open Operations Notebook", "notebook")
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
	var hints := CheckButton.new()
	hints.name = "ShowAllControlHints"
	hints.text = "Show extended control hints while exploring"
	hints.button_pressed = _input_manager.get_show_control_hints()
	hints.toggled.connect(_input_manager.set_show_control_hints)
	_content.add_child(hints)
	var reduced_motion := CheckButton.new()
	reduced_motion.name = "ReduceMotion"
	reduced_motion.text = "Reduce motion (static guidance indicators)"
	reduced_motion.button_pressed = _input_manager.get_reduced_motion_enabled()
	reduced_motion.toggled.connect(_input_manager.set_reduced_motion_enabled)
	_content.add_child(reduced_motion)
	_add_action_button(tr("MENU_BACK"), "menu")


func _build_mission_info() -> void:
	_title.text = tr("MISSION_INFO_TITLE")
	if not _mission_details.is_empty():
		_add_label(_mission_details)
	else:
		_add_label("Go to MCC-01, review the briefing, and select Start Mission. Connecting to Python alone does not start the mission.")
	var simulation: Dictionary = _mission_state.get("simulation", {})
	var spacecraft: Dictionary = _mission_state.get("spacecraft", {})
	_add_label("Session: %s · Clock: %s" % [str(_mission_state.get("session_id", "not started")), str(simulation.get("status", "paused"))])
	_add_label("Virtual time: %.3f s · Spacecraft status: %s" % [float(simulation.get("current_time_s", 0.0)), str(spacecraft.get("operational_status", "Unavailable"))])
	_add_label("Optional objectives: %d/%d · %s" % [int(_mission_summary.get("optional_completed", 0)), int(_mission_summary.get("optional_total", 0)), str(_mission_summary.get("mission_status", "not started"))])
	_add_action_button("Open Operations Notebook", "notebook")
	_add_action_button(tr("MENU_BACK"), "menu")


func _build_mission_complete() -> void:
	_title.text = "MISSION COMPLETE"
	var total := int(_mission_summary.get("required_total", 0))
	_add_label("%s\n%d/%d required objectives completed." % [
		str(_mission_summary.get("mission_title", "Mission 00 — Establishing Contact")), total, total,
	])
	_add_label("You established a virtual link and reviewed the training spacecraft's simulated engineering data.")
	_add_label("Training complete — more missions are planned.")
	_add_action_button("Review Results", "review_results")
	_add_action_button(tr("UI_BACK_TO_GAME"), "resume")
	_add_action_button("Restart Mission", "confirm_reset")


func _add_help_category(title: String, body: String) -> void:
	var category := PanelContainer.new()
	category.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(category)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	category.add_child(column)
	var toggle := Button.new()
	toggle.text = title + "  +"
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(toggle)
	var detail := Label.new()
	detail.text = body
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.visible = false
	column.add_child(detail)
	toggle.pressed.connect(func() -> void:
		detail.visible = not detail.visible
		toggle.text = title + ("  −" if detail.visible else "  +")
	)


func _add_action_button(text_value: String, action: String) -> Button:
	var button := Button.new()
	button.name = "MenuAction_%s" % action
	button.text = text_value
	button.custom_minimum_size.y = 40.0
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
			action_requested.emit("resume")
		"menu", "controls", "settings", "mission", "help", "mission_help", "mission_complete":
			open_view(action)
		"tutorial", "review_results", "notebook", "start_training_mission", "restart_tutorial":
			action_requested.emit(action)
		"tutorial_lesson":
			action_requested.emit("tutorial_lesson:%d" % _tutorial_lesson_index)
		"replay_training":
			request_reset_confirmation()
		"confirm_reset":
			request_restart_confirmation("mission")
		"restart_training":
			request_restart_confirmation("training")
		"start_over":
			request_restart_confirmation("start_over")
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
