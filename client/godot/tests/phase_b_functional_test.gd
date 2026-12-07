extends SceneTree

const MAIN_SCENE: PackedScene = preload("res://scenes/world/mission_control.tscn")
const MENU_SCRIPT: Script = preload("res://scripts/game_menu.gd")
const INPUT_MANAGER_SCRIPT: Script = preload("res://scripts/input_manager.gd")
const API_CLIENT_SCRIPT: Script = preload("res://scripts/api_client.gd")
const DOOR = preload("res://scripts/facility_door.gd")

var _failed := false
var _observed_menu_actions: Array[String] = []
var _input_manager: PatchBeyondInputManager
var _api_client: PatchBeyondApiClient


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var tutorial_preferences_path := OS.get_environment("TEMP").path_join("patch-beyond-functional-tutorial.cfg")
	OS.set_environment("PATCH_BEYOND_TUTORIAL_PATH", tutorial_preferences_path)
	var tutorial_preferences := ConfigFile.new()
	tutorial_preferences.set_value("tutorial", "first_prompt_seen", false)
	tutorial_preferences.save(tutorial_preferences_path)
	_input_manager = root.get_node_or_null("InputManager") as PatchBeyondInputManager
	if _input_manager == null:
		_input_manager = INPUT_MANAGER_SCRIPT.new() as PatchBeyondInputManager
		_input_manager.name = "InputManager"
		root.add_child(_input_manager)
	_api_client = root.get_node_or_null("ApiClient") as PatchBeyondApiClient
	if _api_client == null:
		_api_client = API_CLIENT_SCRIPT.new() as PatchBeyondApiClient
		_api_client.name = "ApiClient"
		root.add_child(_api_client)
	var mission := MAIN_SCENE.instantiate() as Node2D
	root.add_child(mission)
	await process_frame
	var launch_menu: MissionGameMenu = mission.get_node("UI/GameMenu")
	_check(launch_menu.is_menu_open(), "The main menu did not appear on launch")
	var launch_actions: Dictionary = launch_menu.get("_action_buttons")
	for action in ["tutorial", "start_training_mission", "controls", "settings", "quit"]:
		_check(launch_actions.has(action), "The launch menu is missing %s" % action)
	_check(not launch_actions.has("resume"), "A fresh launch should not offer a spurious Back to Game action")
	(launch_actions.get("tutorial") as Button).pressed.emit()
	await process_frame
	_check(mission.training.tutorial_active and mission.training.tutorial_index == 0, "Start Tutorial did not begin the movement lesson")
	var movement_action: GuidedAction = mission.training.current_guided_action()
	_check(movement_action.is_valid() and movement_action.id == "tutorial.movement", "Tutorial did not expose its stable GuidedAction")
	var tutorial_start: Vector2 = mission.get_node("Player").global_position
	Input.action_press("move_right")
	for _frame in range(18):
		await physics_frame
	Input.action_release("move_right")
	for _frame in range(2):
		await process_frame
	_check(mission.get_node("Player").global_position.distance_to(tutorial_start) >= 8.0, "The movement lesson did not cause real character movement")
	_check(mission.training._tutorial_lesson_complete, "The movement lesson did not complete from actual movement evidence")
	_check(mission.training.guide.required_completed() == 0, "Tutorial movement changed mission objective progress")
	mission.training._tutorial_primary.pressed.emit()
	await process_frame
	var tutorial_player := mission.get_node("Player") as PatchessePlayer
	_check(mission.training.tutorial_index == 1 and str(mission.training.TUTORIAL_LESSONS[1]["id"]) == "mission_start", "The tutorial did not teach mission initiation after movement")
	mission.training._update_objective_route()
	var facility_layout := mission.get_node("FacilityLayout")
	var tutorial_route: PackedVector2Array = facility_layout.get("_route")
	var mission_desk := mission.get_node("MissionDesk") as MissionStation
	var desk_interaction_point := mission_desk.interaction_target()
	var desk_approach := desk_interaction_point + (tutorial_player.global_position - desk_interaction_point).normalized() * 48.0
	_check(
		not tutorial_route.is_empty() and tutorial_route[-1].distance_to(desk_approach) < 48.0,
		"The mission-start tutorial did not route to the scene-relative MCC approach point: %s" % tutorial_route
	)
	tutorial_player.global_position = mission_desk.global_position + Vector2(0.0, 36.0)
	for _frame in range(3):
		await physics_frame
	mission.training._open_desk("control")
	var start_mission_action: Button = mission.training.workstation._actions.get_child(0) as Button
	_check(start_mission_action != null and start_mission_action.text == "Start Mission", "Mission initiation lesson did not expose the MCC action")
	_check(not mission.training.get("_tutorial_panel").visible, "Tutorial overlay remained over the MCC workstation")
	var mission_guidance: Label = mission.training.workstation.find_child("GuidedActionText", true, false)
	_check(mission_guidance != null and mission_guidance.text.contains("CURRENT ACTION"), "MCC did not show its embedded current action")
	if start_mission_action != null:
		start_mission_action.pressed.emit()
	if not await _wait_for_session():
		_fail("Mission initiation tutorial could not connect to the Python simulator")
		_finish()
		return
	var mission_start_deadline := Time.get_ticks_msec() + 5000
	while mission.training.guide.mission_status != "active" and Time.get_ticks_msec() < mission_start_deadline:
		await process_frame
	_check(mission.training.guide.mission_status == "active", "Explicit Start Mission did not start the mission through MCC")
	_check(mission.training._tutorial_lesson_complete, "Mission initiation lesson did not require the real mission start event")
	_check(mission.training.guide.required_completed() == 1, "Mission initiation did not record its unique mission objective")
	mission.training._tutorial_primary.pressed.emit()
	await process_frame
	_check(mission.training.tutorial_index == 2, "Continue did not advance to sprint after mission initiation")
	var sprint_start: Vector2 = tutorial_player.global_position
	var tutorial_actions: Array[String] = []
	tutorial_player.action_performed.connect(func(action: String) -> void: tutorial_actions.append(action))
	_send_key(KEY_SHIFT, true)
	_send_key(KEY_D, true)
	for _frame in range(8):
		await physics_frame
	_send_key(KEY_D, false)
	_send_key(KEY_SHIFT, false)
	_check("sprint" in tutorial_actions and tutorial_player.global_position.distance_to(sprint_start) >= 8.0, "Sprint lesson did not produce an observable running action")
	_check(mission.training._tutorial_lesson_complete, "Sprint lesson did not complete from player action evidence")
	mission.training._tutorial_primary.pressed.emit()
	await process_frame
	_check(mission.training.tutorial_index == 3, "Continue did not advance to the crouch lesson")
	_send_key(KEY_CTRL, true)
	await physics_frame
	_send_key(KEY_CTRL, false)
	await process_frame
	_check("crouch" in tutorial_actions and mission.training._tutorial_lesson_complete, "Crouch lesson did not complete from the actual crouch action")
	mission.training._tutorial_primary.pressed.emit()
	await process_frame
	_check(mission.training.tutorial_index == 4, "Continue did not advance to the jump lesson")
	_send_key(KEY_SPACE, true)
	await physics_frame
	_send_key(KEY_SPACE, false)
	await physics_frame
	await process_frame
	var jump_observed := "jump" in tutorial_actions
	var jump_height := float(tutorial_player.get_node("PatchessePlaceholder").get("_jump_height"))
	_check(
		jump_observed and jump_height > 0.0 and mission.training._tutorial_mode == "lesson_complete",
		"Jump lesson did not complete from the actual jump animation"
	)
	mission.training._tutorial_primary.pressed.emit()
	await process_frame
	_check(mission.training.tutorial_index == 5, "Continue did not advance to the interaction lesson")
	mission.training._tutorial_exit.pressed.emit()
	await process_frame
	_check(bool(mission.get_node("Player").get("_controls_enabled")), "Skipping the tutorial did not restore exploration input")
	var hud := mission.get_node("UI/MissionHUD") as MissionControlHud
	var terminal := mission.get_node("UI/CommandTerminal") as VirtualCommandTerminal
	var dashboard := mission.get_node("UI/TelemetryDashboard") as SimulatedTelemetryDashboard
	var game_menu := mission.get_node("UI/GameMenu") as MissionGameMenu
	var player := mission.get_node("Player") as PatchessePlayer
	_check_hud_controls(hud)
	await _check_station_prompts(mission, hud, player)
	await _check_menu_and_rebinding(game_menu)
	await _check_settings(game_menu)
	await _check_shortcuts(mission, game_menu, hud)

	_hud_button(hud, "MenuButton").pressed.emit()
	await process_frame
	_check(game_menu.visible, "The HUD menu button did not open the main menu")
	var main_menu_actions: Dictionary = game_menu.get("_action_buttons")
	var continue_mission_button: Button = main_menu_actions.get("resume")
	_check(continue_mission_button != null and continue_mission_button.text == "Continue Mission", "An active session was not represented by Continue Mission in the menu")
	var reset_without_session: Button = main_menu_actions.get("confirm_reset")
	_check(reset_without_session != null and not reset_without_session.disabled, "Restart Mission was unavailable with the active Python session")
	(main_menu_actions.get("resume") as Button).pressed.emit()
	await process_frame
	_check(not game_menu.visible and bool(player.get("_controls_enabled")), "Resume did not return to gameplay")

	var initial_state := await _wait_for_state("paused", 0.0, 1.0)
	_check(not initial_state.is_empty(), "Initial simulation state did not load")
	_check(str(hud.get("_time_label").text).contains("0.000 s"), "HUD did not display the live virtual time")
	_check(str(hud.get("_status_label").text).contains("Paused"), "HUD did not display the backend pause state")
	_check(str(hud.get("_scale_label").text).contains("1"), "HUD did not display the backend time scale")
	var initial_pending := int(initial_state.get("simulation", {}).get("pending_event_count", -1))
	_check(str(hud.get("_pending_label").text).ends_with(str(initial_pending)), "HUD did not display the backend pending-event count")
	_check(str(hud.get("_mission_label").text).contains("nominal"), "HUD did not display backend mission status")
	_check(_hud_button(hud, "PauseButton").disabled, "Pause should be disabled while paused")
	_check(not _hud_button(hud, "ResumeButton").disabled, "Resume should be enabled while paused")
	_check(_hud_button(hud, "NextEventButton").disabled, "Next Event should be disabled without pending events")
	var session_before_tutorial := _api_client.session_token
	var mission_desk_for_resume := mission.get_node("MissionDesk") as Node2D
	player.global_position = mission_desk_for_resume.global_position + Vector2(0.0, 36.0)
	for _frame in range(3):
		await physics_frame
	mission.training._open_desk("control")
	var start_mission_button: Button = mission.training.workstation._actions.get_child(0) as Button
	_check(start_mission_button != null and start_mission_button.text == "Resume Mission", "MCC did not offer Resume Mission for the active session")
	if start_mission_button != null:
		start_mission_button.pressed.emit()
	await process_frame
	_check(mission.training.guide.mission_status == "active" and mission.training.guide.required_completed() == 1, "Resume Mission did not preserve active mission progress")
	var session_id_before_tutorial: String = mission.training.guide.session_id
	var progress_before_tutorial: int = mission.training.guide.required_completed()
	mission.training.open_tutorial_lesson(0)
	await process_frame
	_check(mission.training.tutorial_active, "Help could not open an independent tutorial lesson")
	mission.training._on_tutorial_exit()
	await process_frame
	var state_after_tutorial := await _request("read_state")
	var simulation_after_tutorial: Dictionary = state_after_tutorial.get("payload", {}).get("simulation", {})
	_check(_api_client.session_token == session_before_tutorial, "Opening or closing a tutorial lesson replaced the active Python session")
	_check(str(state_after_tutorial.get("payload", {}).get("session_id", "")) == session_id_before_tutorial, "Tutorial review changed the active Python session ID")
	_check(mission.training.guide.required_completed() == progress_before_tutorial, "Tutorial review changed required mission progress")
	_check(is_equal_approx(float(simulation_after_tutorial.get("current_time_s", -1.0)), float(initial_state.get("simulation", {}).get("current_time_s", 0.0))), "Tutorial review changed Python scientific time")
	var notebook_token := _api_client.session_token
	var notebook_state := initial_state.duplicate(true)
	_send_key(KEY_F5, true)
	await process_frame
	_send_key(KEY_F5, false)
	await process_frame
	_check(mission.notebook.visible and not bool(player.get("_controls_enabled")), "F5 did not open the Operations Notebook as a gameplay-blocking interface")
	_check(_api_client.session_token == notebook_token, "Opening the notebook changed the Python session")
	_send_key(KEY_ESCAPE, true)
	await process_frame
	_send_key(KEY_ESCAPE, false)
	await process_frame
	var after_notebook_state := await _request("read_state")
	var after_notebook_simulation: Dictionary = after_notebook_state.get("payload", {}).get("simulation", {})
	_check(not mission.notebook.visible and bool(player.get("_controls_enabled")), "Closing the notebook did not restore gameplay controls")
	_check(str(after_notebook_state.get("payload", {}).get("session_id", "")) == str(notebook_state.get("session_id", "")), "Notebook open/close replaced the active Python session")
	_check(str(after_notebook_simulation.get("status", "")) == str(notebook_state.get("simulation", {}).get("status", "")), "Notebook open/close changed scientific clock status")
	_check(is_equal_approx(float(after_notebook_simulation.get("current_time_s", -1.0)), float(notebook_state.get("simulation", {}).get("current_time_s", 0.0))), "Notebook open/close advanced scientific time")
	mission.training.open_tutorial_lesson(10)
	_send_key(KEY_F5, true)
	await process_frame
	_send_key(KEY_F5, false)
	await process_frame
	_check(mission.notebook.visible, "The Notebook tutorial lesson did not open through its configured shortcut")
	_send_key(KEY_ESCAPE, true)
	await process_frame
	_send_key(KEY_ESCAPE, false)
	await process_frame
	_check(mission.training._tutorial_lesson_complete, "The Notebook lesson did not complete after opening and closing the real notebook")
	_check(_api_client.session_token == notebook_token and mission.training.guide.required_completed() == progress_before_tutorial, "The Notebook lesson changed the active mission session")
	mission.training._on_tutorial_exit()
	await process_frame
	mission.training.open_tutorial_lesson(11)
	_hud_button(hud, "RestartMissionQuickAccess").pressed.emit()
	await process_frame
	var tutorial_restart_confirmation := game_menu.find_child("ResetConfirmation", true, false) as Control
	_check(tutorial_restart_confirmation != null and tutorial_restart_confirmation.visible, "The Restart tutorial lesson did not open the real confirmation dialog")
	var tutorial_restart_cancel := game_menu.find_child("CancelResetButton", true, false) as Button
	if tutorial_restart_cancel != null:
		tutorial_restart_cancel.pressed.emit()
	await process_frame
	_check(mission.training._tutorial_lesson_complete, "The Restart lesson did not require Cancel after opening confirmation")
	_check(_api_client.session_token == notebook_token and mission.training.guide.required_completed() == progress_before_tutorial, "Canceling Restart changed the mission session or progress")
	mission.training._on_tutorial_exit()
	game_menu.close_menu()
	await process_frame

	_hud_button(hud, "ResumeButton").pressed.emit()
	var running_state := await _wait_for_state("running")
	_check(not running_state.is_empty(), "Resume button did not advance the backend pause state")
	_check(not _hud_button(hud, "PauseButton").disabled, "Pause should enable after resume")
	_hud_button(hud, "PauseButton").pressed.emit()
	var paused_state := await _wait_for_state("paused")
	_check(not paused_state.is_empty(), "Pause button did not pause the backend clock")
	_check(not _hud_button(hud, "ResumeButton").disabled, "Resume should enable after pause")
	var position_during_paused_clock: Vector2 = player.global_position
	Input.action_press("move_right")
	for _frame in range(18):
		await physics_frame
	Input.action_release("move_right")
	_check(player.global_position.distance_to(position_during_paused_clock) > 8.0, "Pausing the Python scientific clock also paused Patchesse's movement")

	var scale_spin := hud.find_child("CustomTimeScale", true, false) as SpinBox
	scale_spin.value = 10_000.0
	_hud_button(hud, "ApplyScaleButton").pressed.emit()
	var scaled_state := await _wait_for_state("paused", -1.0, 10_000.0)
	_check(not scaled_state.is_empty(), "Custom time scale button did not update Python")
	var scale_presets := hud.find_child("TimeScalePresets", true, false) as OptionButton
	for index in range(scale_presets.item_count):
		scale_presets.select(index)
		scale_presets.item_selected.emit(index)
		var factor := float(scale_presets.get_item_metadata(index))
		var preset_state := await _wait_for_state("paused", -1.0, factor)
		_check(not preset_state.is_empty(), "Time scale preset ×%s did not update Python" % factor)

	var computer_station_for_terminal := mission.get_node("ComputerStation") as Node2D
	player.global_position = computer_station_for_terminal.global_position + Vector2(0.0, 36.0)
	for _frame in range(3):
		await physics_frame
	_hud_button(hud, "TerminalButton").pressed.emit()
	await process_frame
	_check(terminal.visible, "Terminal shortcut button did not open the terminal")
	_check(_input_manager.is_text_entry_focused(), "Terminal did not focus its command field")
	var paused_before_text_p := await _request("read_state")
	_send_key(KEY_P, true)
	await process_frame
	_send_key(KEY_P, false)
	await process_frame
	var paused_after_text_p := await _request("read_state")
	_check(
		str(paused_before_text_p.get("payload", {}).get("simulation", {}).get("status", ""))
		== str(paused_after_text_p.get("payload", {}).get("simulation", {}).get("status", "")),
		"P changed scientific time while the terminal field had focus"
	)
	var entry := terminal.get_node("Panel/Margin/Column/Entry") as LineEdit
	_check(entry.has_focus(), "Terminal command field lost focus")
	for _attempt in range(300):
		if not (terminal.get("_catalog_by_name") as Dictionary).is_empty():
			break
		await process_frame
	_check(not terminal.get("_catalog_by_name").is_empty(), "Terminal did not load Python command help")
	var unknown_command: Dictionary = terminal.call("_parse_command", "not_a_command")
	_check(not bool(unknown_command.get("valid", true)), "Unknown command was not rejected by the terminal")
	var invalid_transition: Dictionary = terminal.call("_parse_command", "transition_state impossible")
	_check(not bool(invalid_transition.get("valid", true)), "Invalid state value was not rejected by the terminal")
	var valid_transition: Dictionary = terminal.call("_parse_command", "transition_state safe_mode")
	_check(bool(valid_transition.get("valid", false)), "A supported transition was rejected by the Python catalog")
	entry.clear()
	entry.text = "request"
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	terminal.call("_on_entry_gui_input", tab)
	_check(entry.text == "request", "The command reference autocompleted a command instead of requiring manual typing")
	entry.clear()
	terminal.call("_on_text_submitted", "request_telemetry")
	await _wait_for_terminal_submission(terminal)
	_check(entry.text.is_empty(), "A submitted command was automatically inserted back into the editor")
	var submitted_state := await _request("read_state")
	var submitted_commands: Array = submitted_state.get("payload", {}).get("commands", [])
	_check(submitted_commands.size() == 1, "Terminal did not submit exactly one backend command")
	var command_id := ""
	if not submitted_commands.is_empty():
		var submitted: Dictionary = submitted_commands.back()
		command_id = str(submitted.get("command_id", ""))
		_check(str(submitted.get("status", "")) == "in_transit", "Command did not enter outbound propagation")

	_send_key(KEY_ESCAPE, true)
	await process_frame
	_send_key(KEY_ESCAPE, false)
	await process_frame
	_check(not terminal.visible, "Escape did not close the active terminal panel first")
	_check(bool(player.get("_controls_enabled")), "Closing the terminal did not restore player controls")
	_check(_hud_button(hud, "ConnectButton").has_focus(), "Closing the terminal did not restore HUD keyboard focus")

	await _step_and_check(mission, 1.0, ["processing", "in_transit"])
	await _step_and_check(mission, 1.25, ["response_in_transit", "processing"])
	var completed_state := await _step_and_check(mission, 2.25, ["completed"])
	_check(str(hud.get("_time_label").text).contains("2.250 s"), "HUD did not refresh after advancing a backend event")
	var completed_command := _find_command(completed_state, command_id)
	_check(
		is_equal_approx(float(completed_command.get("response_time_s", -1.0)), 2.25),
		"The command response did not arrive at the modeled 2.25-second round trip"
	)
	var telemetry := await _request("read_telemetry")
	var packets: Array = telemetry.get("payload", {}).get("packets", [])
	_check(packets.size() == 1, "Completed request_telemetry did not produce exactly one packet")
	if not packets.is_empty():
		var packet: Dictionary = packets[0]
		var measurements: Array = packet.get("measurements", [])
		_check(not str(packet.get("source", "")).is_empty(), "Telemetry source was missing")
		_check(not str(packet.get("model_version", "")).is_empty(), "Telemetry model version was missing")
		_check(not measurements.is_empty(), "Telemetry measurements were missing")
		if not measurements.is_empty():
			var measurement: Dictionary = measurements[0]
			_check(str(measurement.get("provenance", "")) == "Simulated", "Telemetry provenance was not marked Simulated")
			_check(measurement.has("unit") and measurement.has("generated_time_s"), "Telemetry unit or virtual timestamp was missing")
	_check(_hud_button(hud, "NextEventButton").disabled, "Next Event should disable after the event queue is empty")

	await _check_reset_confirmation(mission, game_menu)
	await _check_telemetry_button(mission, hud, dashboard)
	_check(bool(player.get("_controls_enabled")), "Closing telemetry did not restore player controls")
	_check(_hud_button(hud, "ConnectButton").has_focus(), "Closing telemetry did not restore HUD keyboard focus")
	await _check_quit_action()
	if _failed:
		quit(1)
	else:
		print("PASS: tutorial movement/sprint/crouch/jump evidence, HUD, settings, rebinding, focus, pause, time scale, commands, telemetry, reset")
		quit(0)


func _check_hud_controls(hud: MissionControlHud) -> void:
	for node_name in [
		"ConnectButton", "PauseButton", "ResumeButton", "NextEventButton",
		"TimeScalePresets", "CustomTimeScale", "ApplyScaleButton",
		"TelemetryButton", "TerminalButton", "MissionButton", "HelpButton", "MenuButton",
		"NeedHelpButton", "HelpQuickAccess", "MissionQuickAccess", "TelemetryQuickAccess",
		"TerminalQuickAccess", "NotebookQuickAccess", "ClockQuickAccess", "NextEventQuickAccess",
		"RestartMissionQuickAccess", "MenuQuickAccess",
	]:
		_check(hud.find_child(node_name, true, false) != null, "HUD control missing: %s" % node_name)
	var control_guide := hud.find_child("CompactControlsGuide", true, false) as Label
	_check(control_guide != null and control_guide.text.contains("Arrows") and control_guide.text.contains("Interact"), "Persistent control bar did not show real movement/interact bindings")


func _hud_button(hud: MissionControlHud, node_name: String) -> Button:
	return hud.find_child(node_name, true, false) as Button


func _check_menu_and_rebinding(game_menu: MissionGameMenu) -> void:
	game_menu.open_view("menu")
	await process_frame
	var controls := game_menu.find_child("MenuAction_controls", true, false) as Button
	_check(controls != null, "Main menu Controls action was not built")
	if controls == null:
		return
	controls.pressed.emit()
	await process_frame
	_check(game_menu.current_view == "controls", "Controls menu action did not open its settings view")
	var original_keys: Array[int] = []
	for event in InputMap.action_get_events("move_up"):
		if event is InputEventKey and event.physical_keycode != 0:
			original_keys.append(event.physical_keycode)
	var rebind := game_menu.find_child("Rebind_move_up", true, false) as Button
	_check(rebind != null, "Move-up reassignment button was not built")
	var cancel_capture := game_menu.find_child("Rebind_move_down", true, false) as Button
	if cancel_capture != null:
		cancel_capture.pressed.emit()
		_send_key(KEY_ESCAPE, true)
		await process_frame
		_send_key(KEY_ESCAPE, false)
		await process_frame
		_check(game_menu.visible and game_menu.current_view == "controls", "Escape closed the menu instead of cancelling key capture")
		_check(str(_input_manager.get("_capture_action")).is_empty(), "Escape did not cancel key capture")
	if rebind != null:
		rebind.pressed.emit()
		_send_key(KEY_F12, true)
		await process_frame
		_send_key(KEY_F12, false)
		await process_frame
		_check(InputMap.action_get_events("move_up").size() == 1, "Rebinding did not replace the selected action")
		var saved_bindings: Array = _input_manager._config.get_value("controls", "move_up", [])
		_check(
			saved_bindings.size() == 1 and int(saved_bindings[0]) == KEY_F12,
			"Rebound controls were not saved to the local preferences file"
		)
	var restore := game_menu.find_child("MenuAction_restore_bindings", true, false) as Button
	if restore != null:
		restore.pressed.emit()
		await process_frame
		_check(_input_manager.get_binding_text("move_up") == "W / Up", "Restore defaults did not restore WASD and arrows")
	_input_manager._apply_keys("move_up", original_keys)
	_input_manager._save_preferences()
	game_menu.close_menu()
	await process_frame


func _check_settings(game_menu: MissionGameMenu) -> void:
	var original_resolution := _input_manager.get_resolution_index()
	var original_mode := _input_manager.is_fullscreen()
	var original_scale := _input_manager.get_ui_scale()
	game_menu.open_view("settings")
	await process_frame
	var resolution := game_menu.find_child("ResolutionSelector", true, false) as OptionButton
	var mode := game_menu.find_child("WindowModeSelector", true, false) as OptionButton
	var scale := game_menu.find_child("UIScaleSlider", true, false) as HSlider
	var reduced_motion := game_menu.find_child("ReduceMotion", true, false) as CheckButton
	_check(resolution != null and resolution.item_count == 6, "Resolution settings were unavailable")
	_check(mode != null and mode.item_count == 2, "Window mode settings were unavailable")
	_check(scale != null, "UI scale setting was unavailable")
	_check(reduced_motion != null, "Reduced-motion accessibility preference was unavailable")
	if resolution != null:
		resolution.select(2)
		resolution.item_selected.emit(2)
		_check(_input_manager.get_resolution_index() == 2, "Resolution setting did not persist")
	if mode != null:
		mode.select(1 if not original_mode else 0)
		mode.item_selected.emit(1 if not original_mode else 0)
		_check(_input_manager.is_fullscreen() != original_mode, "Window mode setting did not update")
	if scale != null:
		scale.value = 1.2
		_check(is_equal_approx(_input_manager.get_ui_scale(), 1.2), "UI scale slider did not update the display preference")
	if reduced_motion != null:
		var original_reduced_motion := _input_manager.get_reduced_motion_enabled()
		reduced_motion.button_pressed = not original_reduced_motion
		reduced_motion.toggled.emit(not original_reduced_motion)
		_check(_input_manager.get_reduced_motion_enabled() != original_reduced_motion, "Reduced-motion setting did not update accessibility preferences")
		_input_manager.set_reduced_motion_enabled(original_reduced_motion)
	_input_manager.set_display_resolution(original_resolution)
	_input_manager.set_display_mode(original_mode)
	_input_manager.set_ui_scale(original_scale)
	game_menu.close_menu()
	await process_frame


func _check_shortcuts(
	mission: Node2D,
	game_menu: MissionGameMenu,
	hud: MissionControlHud
) -> void:
	_send_key(KEY_F1, true)
	await process_frame
	_send_key(KEY_F1, false)
	await process_frame
	_check(game_menu.visible and game_menu.current_view == "help", "F1 did not open help")
	_check(not hud.find_child("CompactControlsGuide", true, false).visible, "F1 did not hide the compact guide while help is open")
	_send_key(KEY_ESCAPE, true)
	await process_frame
	_send_key(KEY_ESCAPE, false)
	await process_frame
	_check(not game_menu.visible, "Escape did not close the help panel")
	_check(hud.find_child("CompactControlsGuide", true, false).visible, "F1 help did not restore the compact guide on close")
	_send_key(KEY_F2, true)
	await process_frame
	_send_key(KEY_F2, false)
	await process_frame
	_check(game_menu.visible and game_menu.current_view == "mission", "F2 did not open mission information")
	_check(game_menu.find_child("MenuAction_notebook", true, false) != null, "Mission Information did not expose the Operations Notebook")
	game_menu.close_menu()
	await process_frame
	var player := mission.get_node("Player") as PatchessePlayer
	var initial_mission_event: String = mission.training.guide.current_event()
	_send_key(KEY_F3, true)
	await process_frame
	_send_key(KEY_F3, false)
	await process_frame
	_check(not mission.get_node("UI/TelemetryDashboard").visible, "F3 opened TLM-01 while Patchesse was outside its range")
	_check(mission.training.guide.current_event() == initial_mission_event, "F3 away from TLM-01 advanced the mission")
	var telemetry_station := mission.get_node("TelemetryStation") as Node2D
	player.global_position = telemetry_station.global_position + Vector2(0.0, 36.0)
	for _frame in range(3):
		await physics_frame
	_send_key(KEY_F3, true)
	await process_frame
	_send_key(KEY_F3, false)
	await process_frame
	_check(mission.get_node("UI/TelemetryDashboard").visible, "F3 did not open telemetry while Patchesse was at TLM-01")
	_send_key(KEY_ESCAPE, true)
	await process_frame
	_send_key(KEY_ESCAPE, false)
	await process_frame
	_check(not mission.get_node("UI/TelemetryDashboard").visible, "Escape did not close telemetry")
	_send_key(KEY_F4, true)
	await process_frame
	_send_key(KEY_F4, false)
	await process_frame
	_check(not mission.get_node("UI/CommandTerminal").visible, "F4 opened COM-01 while Patchesse was away from its range")
	var computer_station := mission.get_node("ComputerStation") as Node2D
	player.global_position = computer_station.global_position + Vector2(0.0, 36.0)
	for _frame in range(3):
		await physics_frame
	_send_key(KEY_F4, true)
	await process_frame
	_send_key(KEY_F4, false)
	await process_frame
	_check(mission.get_node("UI/CommandTerminal").visible, "F4 did not open the command terminal")
	var terminal_entry := mission.terminal.get_node("Panel/Margin/Column/Entry") as LineEdit
	terminal_entry.grab_focus()
	var session_before_notebook: String = str(mission._api_client.session_token)
	_send_key(KEY_F5, true)
	await process_frame
	_send_key(KEY_F5, false)
	await process_frame
	_check(mission.notebook.visible and not mission.get_node("UI/CommandTerminal").visible, "F5 did not open the notebook while the command entry had focus")
	_check(mission._api_client.session_token == session_before_notebook, "F5 changed the Python session")
	_send_key(KEY_F5, true)
	await process_frame
	_send_key(KEY_F5, false)
	await process_frame
	_check(mission.get_node("UI/CommandTerminal").visible and terminal_entry.has_focus(), "Closing the notebook did not restore the command terminal and input focus")
	_send_key(KEY_ESCAPE, true)
	await process_frame
	_send_key(KEY_ESCAPE, false)
	await process_frame
	_check(not mission.get_node("UI/CommandTerminal").visible, "Escape did not close the terminal opened with F4")
	var notebook_quick := _hud_button(hud, "NotebookQuickAccess")
	_check(notebook_quick != null, "Persistent bar did not expose a clickable Notebook action")
	if notebook_quick != null:
		notebook_quick.pressed.emit()
		await process_frame
		_check(mission.notebook.visible, "Clickable Notebook quick access did not open Operations Notebook")
		mission._close_notebook()
	game_menu.open_view("menu")
	await process_frame
	var notebook_button := game_menu.find_child("MenuAction_notebook", true, false) as Button
	_check(notebook_button != null, "The pause/main menu did not expose the Operations Notebook")
	if notebook_button != null:
		notebook_button.pressed.emit()
		await process_frame
		_check(mission.notebook.visible, "Main menu notebook action did not open the notebook")
		mission._close_notebook()
	game_menu.open_view("help")
	await process_frame
	var help_notebook_button := game_menu.find_child("MenuAction_notebook", true, false) as Button
	_check(help_notebook_button != null, "F1 Help did not expose the Operations Notebook")
	game_menu.close_menu()
	_check(bool(mission.get_node("Player").get("_controls_enabled")), "Closing shortcut panels did not restore movement")


func _check_station_prompts(mission: Node2D, hud: MissionControlHud, player: PatchessePlayer) -> void:
	var prompt := hud.find_child("InteractionPrompt", true, false) as Label
	var keycap := hud.find_child("InteractionPromptKey", true, false) as Label
	var prompt_panel := hud.find_child("InteractionPromptPanel", true, false) as Control
	var terminal_station := mission.get_node("ComputerStation") as Node2D
	player.global_position = terminal_station.global_position + Vector2(0.0, 36.0)
	for _frame in range(3):
		await physics_frame
	_check(prompt_panel.visible and keycap.text == "E" and prompt.text.to_lower().contains("terminal"), "Nearby terminal did not show its contextual key hint")
	var prompt_center := prompt_panel.position + prompt_panel.size * 0.5
	var station_screen_position := terminal_station.get_global_transform_with_canvas().origin
	_check(absf(prompt_center.x - station_screen_position.x) < 120.0 and absf(prompt_center.y - station_screen_position.y) < 120.0, "Interaction hint was not placed beside the active station: center %s, size %s, position %s, target %s" % [prompt_center, prompt_panel.size, prompt_panel.position, station_screen_position])
	var previous_interact_keys: Array[int] = []
	for event in InputMap.action_get_events("interact"):
		if event is InputEventKey and event.physical_keycode != 0:
			previous_interact_keys.append(event.physical_keycode)
	_input_manager._apply_keys("interact", [KEY_F11])
	_input_manager.bindings_changed.emit()
	_check(keycap.text == "F11", "Nearby interaction key hint did not reflect a remapped key")
	_input_manager._apply_keys("interact", previous_interact_keys)
	_input_manager.bindings_changed.emit()
	player.global_position = terminal_station.global_position + Vector2(0.0, 100.0)
	for _frame in range(3):
		await physics_frame
	_check(prompt.text.is_empty() and not prompt_panel.visible, "Interaction prompt did not disappear outside station range")


func _check_reset_confirmation(mission: Node2D, game_menu: MissionGameMenu) -> void:
	var token_before := _api_client.session_token
	var notebook_count: int = mission.notebook._entries.size()
	var tutorial_progress_before: Dictionary = mission.training.tutorial_progress()
	var mission_status_before_training: String = mission.training.guide.mission_status
	var mission_progress_before_training: int = mission.training.guide.required_completed()
	game_menu.open_view("menu")
	await process_frame
	var restart_training_button: Button = game_menu.get("_action_buttons").get("restart_training")
	_check(restart_training_button != null, "Main menu did not expose Restart Training")
	if restart_training_button != null:
		restart_training_button.pressed.emit()
		await process_frame
		var training_confirmation := game_menu.find_child("ResetConfirmation", true, false) as Control
		_check(training_confirmation != null and training_confirmation.visible, "Restart Training did not require confirmation")
		var cancel_training := game_menu.find_child("CancelResetButton", true, false) as Button
		if cancel_training != null:
			cancel_training.pressed.emit()
		await process_frame
		_check(_api_client.session_token == token_before, "Canceling Restart Training changed the Python session")
		_check(mission.training.guide.mission_status == mission_status_before_training and mission.training.guide.required_completed() == mission_progress_before_training, "Canceling Restart Training changed mission progress")
		_check(mission.training.tutorial_progress().get("completed_ids", []) == tutorial_progress_before.get("completed_ids", []), "Canceling Restart Training changed tutorial progress")
		restart_training_button = game_menu.get("_action_buttons").get("restart_training")
		restart_training_button.pressed.emit()
		await process_frame
		var confirm_training := game_menu.find_child("ConfirmResetButton", true, false) as Button
		if confirm_training != null:
			confirm_training.pressed.emit()
		await process_frame
		_check(_api_client.session_token == token_before, "Restart Training replaced the active Python session")
		_check(mission.training.guide.mission_status == mission_status_before_training and mission.training.guide.required_completed() == mission_progress_before_training, "Restart Training changed mission progress")
		_check(mission.training._tutorial_mode == "welcome" and mission.training.tutorial_progress().get("completed_ids", []).is_empty(), "Confirmed Restart Training did not reset only the tutorial progression")
		mission.training._tutorial_exit.pressed.emit()
		await process_frame
		tutorial_progress_before = mission.training.tutorial_progress()
		game_menu.open_view("menu")
		await process_frame
	var reset_button: Button = game_menu.get("_action_buttons").get("confirm_reset")
	_check(reset_button != null and not reset_button.disabled, "Reset action was unavailable in an active session")
	if reset_button == null:
		return
	reset_button.pressed.emit()
	await process_frame
	var confirmation := game_menu.find_child("ResetConfirmation", true, false) as Control
	_check(confirmation != null and confirmation.visible, "Reset did not require explicit confirmation")
	if confirmation != null:
		_send_key(KEY_ESCAPE, true)
		await process_frame
		_send_key(KEY_ESCAPE, false)
		await process_frame
		_check(not confirmation.visible and game_menu.visible, "Escape should cancel only the reset dialog")
		_check(_api_client.session_token == token_before, "Canceling reset changed the Python session")
		reset_button.pressed.emit()
		await process_frame
		_check(confirmation.visible, "Reset confirmation did not reopen after cancel")
		var confirm_button := confirmation.find_child("ConfirmResetButton", true, false) as Button
		_check(confirm_button != null, "Styled reset confirmation button was missing")
		if confirm_button == null:
			return
		confirm_button.pressed.emit()
		var reset_state := await _wait_for_state("paused", 0.0, 1.0)
		_check(not reset_state.is_empty(), "Confirmed reset did not reset the simulation clock")
		_check(_api_client.session_token != token_before, "Confirmed reset did not issue a new session token")
		var mission_deadline := Time.get_ticks_msec() + 3000
		while mission.training.guide.mission_status != "available" and Time.get_ticks_msec() < mission_deadline:
			await process_frame
		_check(mission.training.guide.mission_status == "available" and mission.training.guide.required_completed() == 0, "Restart Mission did not clear mission progression")
		_check(mission.get_node("CommunicationsDoor").get("state") == DOOR.State.LOCKED, "Restart Mission did not restore the locked Communications door")
		_check(mission.get_node("Player").global_position.distance_to(Vector2(214, 470)) < 2.0, "Restart Mission did not return Patchesse to MCC-01")
		_check(mission.notebook._entries.size() == notebook_count, "Restart Mission deleted Operations Notebook entries")
		game_menu.open_view("menu")
		await process_frame
		var start_over_button := game_menu.find_child("MenuAction_start_over", true, false) as Button
		_check(start_over_button != null, "Main menu did not expose Start Over")
		if start_over_button != null:
			var token_before_start_over := _api_client.session_token
			start_over_button.pressed.emit()
			await process_frame
			var start_over_cancel := game_menu.find_child("CancelResetButton", true, false) as Button
			_check(game_menu.is_reset_confirmation_open(), "Start Over did not ask for confirmation")
			if start_over_cancel != null:
				start_over_cancel.pressed.emit()
			await process_frame
			_check(_api_client.session_token == token_before_start_over, "Canceling Start Over changed the Python session")
			_check(mission.training.guide.mission_status == "available", "Canceling Start Over changed mission progress")
			_check(mission.training.tutorial_progress().get("completed_ids", []) == tutorial_progress_before.get("completed_ids", []), "Canceling Start Over changed tutorial progress")
			start_over_button = game_menu.find_child("MenuAction_start_over", true, false) as Button
			if start_over_button != null:
				start_over_button.pressed.emit()
				await process_frame
				var confirm_start_over := game_menu.find_child("ConfirmResetButton", true, false) as Button
				if confirm_start_over != null:
					confirm_start_over.pressed.emit()
				var start_over_deadline := Time.get_ticks_msec() + 5000
				while _api_client.session_token == token_before_start_over and Time.get_ticks_msec() < start_over_deadline:
					await process_frame
				var reset_tutorial_state := await _wait_for_state("paused", 0.0, 1.0)
				_check(not reset_tutorial_state.is_empty(), "Start Over did not reset the Python session")
				_check(_api_client.session_token != token_before_start_over, "Start Over did not create a fresh Python session")
				_check(mission.training._tutorial_mode == "welcome" and mission.training.tutorial_progress().get("completed_ids", []).is_empty(), "Start Over did not reset tutorial progress and return to its welcome screen")
				_check(mission.training.guide.mission_status == "available", "Start Over did not reset mission progress")
				_check(mission.notebook._entries.size() == notebook_count, "Start Over deleted Operations Notebook entries")
				mission.training._tutorial_exit.pressed.emit()
				await process_frame
	game_menu.close_menu()
	await process_frame


func _check_telemetry_button(mission: Node2D, hud: MissionControlHud, dashboard: SimulatedTelemetryDashboard) -> void:
	var player := mission.get_node("Player") as PatchessePlayer
	var telemetry_station := mission.get_node("TelemetryStation") as Node2D
	player.global_position = telemetry_station.global_position + Vector2(0.0, 36.0)
	for _frame in range(3):
		await physics_frame
	_hud_button(hud, "TelemetryButton").pressed.emit()
	await process_frame
	_check(dashboard.visible, "Telemetry HUD button did not open the dashboard")
	var close_button := dashboard.find_child("CloseButton", true, false) as Button
	_check(close_button != null, "Telemetry close button missing")
	if close_button != null:
		close_button.pressed.emit()
		await process_frame
	_check(not dashboard.visible, "Telemetry close button did not close the dashboard")


func _check_quit_action() -> void:
	var isolated_menu := MENU_SCRIPT.new() as MissionGameMenu
	root.add_child(isolated_menu)
	await process_frame
	isolated_menu.open_view("menu")
	await process_frame
	isolated_menu.action_requested.connect(_record_menu_action)
	var quit_button := isolated_menu.find_child("MenuAction_quit", true, false) as Button
	_check(quit_button != null, "Quit action missing from main menu")
	if quit_button != null:
		quit_button.pressed.emit()
		_check(_observed_menu_actions.has("quit"), "Quit button did not emit its application action")
	isolated_menu.queue_free()


func _record_menu_action(action: String) -> void:
	_observed_menu_actions.append(action)


func _step_and_check(
	mission: Node2D,
	expected_time: float,
	expected_command_statuses: Array
) -> Dictionary:
	var hud := mission.get_node("UI/MissionHUD") as MissionControlHud
	var button := _hud_button(hud, "NextEventButton")
	var pending_state := await _wait_for_pending_event()
	for _attempt in range(60):
		if not button.disabled:
			break
		await process_frame
	_check(
		not pending_state.is_empty() and not button.disabled,
		"Next Event should be enabled while an event is queued; pending=%s hud_pending=%s busy=%s has_session=%s api=%s" % [
			pending_state.get("simulation", {}).get("pending_event_count", -1), hud.get("_pending_events"), hud.get("_busy"), hud.get("_has_session"), mission._api_client.connection_status,
		]
	)
	button.pressed.emit()
	var state := await _wait_for_state("paused", expected_time, -1.0)
	_check(not state.is_empty(), "Next Event did not advance to virtual time %.2f" % expected_time)
	var commands: Array = state.get("commands", [])
	if not commands.is_empty():
		var status := str(commands.back().get("status", ""))
		_check(status in expected_command_statuses, "Unexpected command status at t=%.2f: %s" % [expected_time, status])
		if expected_time < 2.25:
			_check(not commands.back().has("response_time_s") or commands.back()["response_time_s"] == null, "Command response arrived before the modeled round trip")
	return state


func _find_command(state: Dictionary, command_id: String) -> Dictionary:
	for value in state.get("commands", []):
		if value is Dictionary and str(value.get("command_id", "")) == command_id:
			return value
	return {}


func _wait_for_terminal_submission(terminal: VirtualCommandTerminal) -> void:
	for _attempt in range(300):
		if not bool(terminal.get("_submission_pending")):
			return
		await process_frame


func _wait_for_session() -> bool:
	for _attempt in range(600):
		if _api_client.has_session() and _api_client.connection_status == "connected":
			return true
		await process_frame
	return false


func _wait_for_pending_event() -> Dictionary:
	for _attempt in range(60):
		var result := await _request("read_state")
		var state: Dictionary = result.get("payload", {})
		if int(state.get("simulation", {}).get("pending_event_count", 0)) > 0:
			return state
		await process_frame
	return {}


func _wait_for_state(status: String, expected_time := -1.0, expected_scale := -1.0) -> Dictionary:
	for _attempt in range(100):
		var result := await _request("read_state")
		if bool(result.get("succeeded", false)):
			var state: Dictionary = result.get("payload", {})
			var simulation: Dictionary = state.get("simulation", {})
			var status_matches := status.is_empty() or str(simulation.get("status", "")) == status
			var time_matches := expected_time < 0.0 or is_equal_approx(float(simulation.get("current_time_s", -2.0)), expected_time)
			var scale_matches := expected_scale < 0.0 or is_equal_approx(float(simulation.get("time_scale", -2.0)), expected_scale)
			if status_matches and time_matches and scale_matches:
				return state
		await process_frame
	return {}


func _request(method_name: String) -> Dictionary:
	var request_id := int(_api_client.call(method_name))
	while true:
		var response: Array = await _api_client.request_completed
		if int(response[0]) != request_id:
			continue
		return {
			"succeeded": bool(response[1]),
			"response_code": int(response[2]),
			"payload": response[3] as Dictionary,
			"error_message": str(response[4]),
		}
	return {}


func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.device = InputEvent.DEVICE_ID_KEYBOARD
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_fail(message)


func _fail(message: String) -> void:
	_failed = true
	push_error(message)


func _finish() -> void:
	if _failed:
		quit(1)
	else:
		print("PASS: functional Phase B UI/API flow")
		quit(0)
