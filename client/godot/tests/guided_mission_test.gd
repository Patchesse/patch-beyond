extends SceneTree

const WORLD = preload("res://scenes/world/mission_control.tscn")
const DOOR = preload("res://scripts/facility_door.gd")

var mission: Node2D
var failed := false
var capture := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var preferences_path := OS.get_environment("TEMP").path_join("patch-beyond-guided-tutorial.cfg")
	OS.set_environment("PATCH_BEYOND_TUTORIAL_PATH", preferences_path)
	var preferences := ConfigFile.new()
	preferences.set_value("tutorial", "first_prompt_seen", false)
	preferences.save(preferences_path)
	mission = WORLD.instantiate()
	root.add_child(mission)
	await process_frame
	capture = "--capture-training" in OS.get_cmdline_user_args()
	var training = mission.training
	var guide = training.guide
	var door = mission.get_node("CommunicationsDoor")
	var tutorial_progress: Dictionary = training.tutorial_progress()
	var game_menu: MissionGameMenu = mission.get_node("UI/GameMenu")
	_expect(game_menu.is_menu_open(), "The main menu did not appear on launch")
	_expect(tutorial_progress.get("total") == 12 and guide.required_total() == 8, "Tutorial and mission denominators are not separate")
	_expect(not mission.player.get("_controls_enabled"), "The launch menu did not keep gameplay behind the prompt")
	var launch_actions: Dictionary = game_menu.get("_action_buttons")
	for action in ["tutorial", "start_training_mission", "controls", "settings", "quit"]:
		_expect(launch_actions.has(action), "The launch menu is missing %s" % action)
	_expect(not launch_actions.has("resume"), "A fresh launch should not offer a spurious Back to Game action")
	(launch_actions.get("start_training_mission") as Button).pressed.emit()
	await process_frame
	_expect(training.workstation.visible, "Start Training Mission did not open the MCC briefing")
	_expect(guide.mission_status == "not_started", "Opening the training mission silently started it")
	_expect(training.workstation._actions.get_child_count() == 1 and (training.workstation._actions.get_child(0) as Button).text == "Start Mission", "MCC did not require an explicit Start Mission action")
	mission._close_station_panel()
	_expect(mission.player.get("_controls_enabled"), "Skip Tutorial did not restore movement")
	_expect(door.state == DOOR.State.LOCKED, "The COM door should start restricted")
	await _capture("training-mcc-available")
	mission._connect_to_api()
	await _wait_session()
	_expect(guide.mission_status == "available" and guide.required_completed() == 0, "Connecting to Python silently started the mission")
	await _interact_at(Vector2(214, 470), "MissionDesk")
	_expect(training.workstation.visible, "E did not open the MCC mission briefing")
	_expect(training.workstation._actions.get_child_count() == 1 and (training.workstation._actions.get_child(0) as Button).text == "Start Mission", "MCC did not offer the explicit Start Mission action")
	training.workstation.action_selected.emit("start_mission")
	await _wait_event("approach_door")
	_expect(guide.mission_status == "active" and guide.required_completed() == 1, "MCC Start Mission did not start the mission exactly once")
	var active_session_id: String = guide.session_id
	training._open_desk("control")
	_expect(training.workstation._actions.get_child_count() == 1 and (training.workstation._actions.get_child(0) as Button).text == "Resume Mission", "MCC did not offer Resume Mission for an active mission")
	training.workstation.action_selected.emit("resume_mission")
	_expect(guide.session_id == active_session_id and guide.required_completed() == 1, "Resume Mission created a duplicate session or reset progress")
	await _wait_event("approach_door")
	await _travel(Vector2(480, 575))
	_expect(guide.current_event() == "door_open", "Approaching the door should reveal the open-door step")
	await _capture("training-door-closed")
	var stopped := await _travel(Vector2(480, 630), 70)
	_expect(not stopped and mission.player.position.y < 590, "Patchesse crossed the closed door")
	Input.action_press("sprint")
	Input.action_press("jump")
	stopped = await _travel(Vector2(480, 630), 24)
	Input.action_release("sprint")
	Input.action_release("jump")
	_expect(not stopped and mission.player.position.y < 590, "Sprint or jump crossed the closed door")
	await _interact_at(mission.player.position, "CommunicationsDoor")
	var door_open_deadline := Time.get_ticks_msec() + 2000
	while door.state != DOOR.State.OPEN and Time.get_ticks_msec() < door_open_deadline:
		await physics_frame
	_expect(guide.current_event() == "com_near", "Opening the access door did not reveal the COM destination")
	await _capture("training-door-open")
	await _travel(Vector2(480, 625))
	await _travel(Vector2(480, 598))
	door.interact()
	_expect(door.state == DOOR.State.OPEN, "Door closed on an occupied threshold")
	await _travel(Vector2(480, 417))
	door.interact()
	for _frame in range(24):
		await physics_frame
	_expect(door.state == DOOR.State.CLOSED, "Door did not close after the threshold cleared")
	stopped = await _travel(Vector2(480, 311), 65)
	_expect(not stopped and mission.player.position.y >= 352, "Patchesse walked over the COM console")
	await _interact_at(Vector2(480, 364), "ComputerStation")
	await _wait_event("link_read")
	await _capture("training-com")
	mission.terminal.acknowledge_link.emit()
	await _wait_event("command")
	var catalog_deadline := Time.get_ticks_msec() + 6000
	while mission.terminal._command_catalog.is_empty() and Time.get_ticks_msec() < catalog_deadline:
		await process_frame
	_expect(mission._mission_definition_valid, "The live Python command catalog invalidated Mission 00: %s" % "; ".join(mission._mission_validation_errors))
	var entry := mission.terminal.get_node("Panel/Margin/Column/Entry") as LineEdit
	_expect(mission.terminal.find_child("InsertSelectedCommand", true, false) == null, "The searchable command reference still offers command autofill")
	_expect(mission.terminal.find_child("InsertObjectiveCommand", true, false) == null, "The mission guidance still offers command autofill")
	_expect(entry.text.is_empty(), "Opening the command reference prefilled the manual command entry")
	mission.terminal._catalog_search.text = "request_telemetry"
	mission.terminal._show_catalog_help()
	await process_frame
	_expect(mission.terminal._command_selector.item_count == 1, "Python command catalog search did not filter the authoritative registry")
	mission.terminal._catalog_search.clear()
	_expect(guide.current_event() == "command", "Inserting a command submitted it")
	entry.text = "unsupported_command"
	entry.text_submitted.emit(entry.text)
	await process_frame
	_expect(guide.current_event() == "command", "An unsupported command advanced the mission")
	entry.text = "request_telemetry"
	var send_button := mission.terminal.find_child("SendCommandButton", true, false) as Button
	_expect(send_button != null, "Communications station did not show an explicit Send button")
	if send_button != null:
		send_button.pressed.emit()
	else:
		entry.text_submitted.emit(entry.text)
	await _wait_event("arrival")
	_expect(guide.required_completed() == 4, "Mission progress should remain at four completed objectives while the signal is traveling")
	_expect(not mission.terminal._signal_monitor.text.contains("\n"), "COM signal status should fit on one readable line")
	await _capture("training-command")
	mission.terminal.next_event_requested.emit()
	await _wait_event("processing")
	_expect(guide.current_event() == "processing" and guide.required_completed() == 4, "The pending processing event completed objectives before Python advanced it")
	mission.terminal.next_event_requested.emit()
	await _wait_event("response")
	var response_instruction: String = training.mission_description()
	_expect(response_instruction.contains("COM-01") and response_instruction.contains("Next Event") and response_instruction.contains("paused") and not response_instruction.to_lower().contains("wait for the return"), "Step 6 did not explain that the paused Python clock needs Next Event at COM-01")
	await _capture("training-response-guidance")
	var need_help := mission.hud.find_child("NeedHelpButton", true, false) as Button
	_expect(need_help != null, "Mission guide did not provide contextual Need Help")
	if need_help != null:
		need_help.pressed.emit()
		_expect(mission.game_menu.current_view == "mission_help" and mission.game_menu._mission_help_text.contains("Python virtual clock is paused"), "Need Help did not explain why the step 6 response is still pending")
		mission.game_menu.close_menu()
	mission.terminal.next_event_requested.emit()
	await _wait_event("telemetry")
	_expect(guide.required_completed() == 5, "The response event alone completed step 6 before TLM inspection")
	var command_record: Dictionary = guide.command_record
	_expect(is_equal_approx(float(command_record.get("response_time_s", -1.0)) - float(command_record.get("submission_time_s", 0.0)), 2.25), "The real Python response differs from the 2.25 s model")
	mission._close_station_panel()
	await _travel(Vector2(735, 391))
	await _travel(Vector2(906, 264))
	await _interact_at(Vector2(906, 226), "TelemetryDoor")
	for _frame in range(26):
		await physics_frame
	await _travel(Vector2(906, 125))
	await _interact_at(Vector2(867, 126), "TelemetryStation")
	_expect(training.mission_description().contains("TLM-01") and training.mission_description().contains("Python provenance"), "Step 6 did not explain the TLM-01 inspection action")
	await _wait_event("interpret")
	_expect(guide.required_completed() == 6, "Receiving telemetry should complete the sixth objective")
	var telemetry_request_button := mission.dashboard.find_child("RequestTelemetryButton", true, false) as Button
	var request_contexts_before: int = mission._request_context.size()
	_expect(telemetry_request_button != null and telemetry_request_button.disabled and telemetry_request_button.tooltip_text.contains("COM-01"), "TLM allowed a new command request instead of directing the player to COM-01")
	mission._request_telemetry_command()
	_expect(mission._request_context.size() == request_contexts_before, "A telemetry request bypassed COM-01 from the TLM dashboard")
	var interpretation_target := mission.dashboard.find_child("TelemetryStatus_nominal", true, false) as Control
	var guided_indicator := training.get("_guided_indicator") as GuidedActionIndicator
	var interpretation_action: GuidedAction = training.current_guided_action()
	_expect(interpretation_target != null and guided_indicator.get("_target") == interpretation_target, "Step 7 guidance did not point at the Python-confirmed interpretation control")
	_expect(interpretation_action.control_target_path == mission.get_path_to(interpretation_target), "Step 7 GuidedAction did not expose the interpretation control path")
	await _capture("training-telemetry")
	_expect(mission.dashboard.find_child("TelemetrySpacecraftVisualization", true, false) != null, "Telemetry screen is missing the spacecraft visualization")
	_expect(mission.dashboard.find_child("TelemetryHistoryToggle", true, false) != null, "Telemetry screen is missing the expandable history view")
	var measurement_scroll := mission.dashboard.get_node("Panel/Margin/Column/Scroll") as ScrollContainer
	var current_measurement := mission.dashboard.find_child("MeasurementCard_1", true, false) as Control
	var current_value: Label = current_measurement.find_child("MeasurementValue", true, false) as Label if current_measurement != null else null
	var current_metadata: Label = current_measurement.find_child("MeasurementProvenance", true, false) as Label if current_measurement != null else null
	_expect(current_value != null and current_metadata != null, "TLM did not show the latest value with its provenance")
	if current_value != null and current_metadata != null:
		_expect(current_value.get_global_rect().position.y >= measurement_scroll.get_global_rect().position.y - 1.0, "Latest TLM value is clipped above the measurement viewport")
		_expect(
			current_metadata.get_global_rect().end.y <= measurement_scroll.get_global_rect().end.y + 1.0,
			"Latest TLM provenance is not visible without scrolling (metadata bottom %.1f, viewport bottom %.1f)" % [
				current_metadata.get_global_rect().end.y, measurement_scroll.get_global_rect().end.y,
			]
		)
	mission.dashboard.interpretation_selected.emit("failed")
	_expect(guide.current_event() == "interpret", "An incorrect interpretation advanced the mission")
	mission.dashboard.interpretation_selected.emit("nominal")
	await _wait_event("review")
	_expect(guide.required_completed() == 7, "Interpreting telemetry should complete the seventh objective")
	mission._close_station_panel()
	await _travel(Vector2(906, 125))
	await _travel(Vector2(906, 390))
	await _travel(Vector2(230, 420), 340)
	await _interact_at(Vector2(228, 420), "MissionDesk")
	await _wait_event("complete")
	training.workstation.action_selected.emit("complete")
	_expect(guide.required_completed() == 8 and guide.mission_status == "completed", "Mission 00 did not finish at 8/8")
	_expect(mission.game_menu.current_view == "mission_complete", "Mission completion did not open the completion screen")
	await _capture("training-complete")
	var back_to_game := mission.game_menu.find_child("MenuAction_resume", true, false) as Button
	if back_to_game != null:
		back_to_game.pressed.emit()
	await process_frame
	_expect(not mission.game_menu.visible and mission.player.get("_controls_enabled"), "Back to Game did not restore exploration")
	_expect(guide.mission_status == "completed" and guide.required_completed() == 8, "Leaving the completion screen cleared completed progress")
	_expect(training._telemetry_received, "Mission completion did not retain the received telemetry for later global review")
	mission._request_telemetry_access()
	for _frame in range(30):
		if mission.dashboard.find_child("MeasurementCard_1", true, false) != null:
			break
		await process_frame
	_expect(mission.dashboard.visible and mission.dashboard.find_child("MeasurementCard_1", true, false) != null, "Previously received telemetry was not reviewable from MCC after mission completion")
	_expect(guide.required_completed() == 8, "Global telemetry review changed completed mission progress")
	mission._close_station_panel()
	mission._open_mission_info()
	_expect(mission.game_menu.current_view == "mission", "Mission Overview did not open")
	_expect(mission.game_menu._mission_summary.get("required_total") == 8, "Mission Overview used a different denominator")
	mission.game_menu.close_menu()
	await _travel(Vector2(764, 407), 260)
	await _travel(Vector2(764, 188))
	await _travel(Vector2(550, 188))
	await _interact_at(Vector2(550, 165), "NavigationDoor")
	for _frame in range(24):
		await physics_frame
	await _travel(Vector2(550, 114))
	await _interact_at(Vector2(499, 109), "NavigationDesk")
	_expect(training.workstation.visible and training.workstation._navigation.visible, "NAV did not open the schematic")
	_expect(guide.required_completed() == 8 and guide.optional_completed() == 1, "Opening NAV changed required progress or failed its optional objective")
	var controls := training.workstation._navigation as HBoxContainer
	(controls.get_child(0) as Button).pressed.emit()
	(controls.get_child(2) as Button).pressed.emit()
	(controls.get_child(3) as Button).pressed.emit()
	var reference := controls.get_child(4) as OptionButton
	reference.select(0)
	reference.item_selected.emit(0)
	_expect(is_equal_approx(training.workstation._schematic._zoom, 1.0) and is_zero_approx(training.workstation._schematic._offset) and training.workstation._schematic._selected == 0, "NAV controls did not pan, reset, and select the Earth reference")
	await _capture("training-nav-connected")
	mission._on_menu_action("reset_simulation")
	await _wait_event("mission_start")
	_expect(guide.required_completed() == 0 and guide.required_total() == 8 and guide.mission_status == "available", "Reset did not restore the same available 8-objective mission")
	if not failed:
		print("PASS: 8-objective Mission 00, real Python telemetry response, traversal/collisions, optional NAV, mission review/completion, reset")
	quit(1 if failed else 0)


func _interact_at(point: Vector2, node_name: String) -> void:
	await _travel(point)
	for _frame in range(3):
		await physics_frame
	var station: Node = mission.get_node(node_name)
	if not mission.player.is_station_in_range(station):
		var overlapping_names := PackedStringArray()
		for body in mission.player.interaction_area.get_overlapping_bodies():
			overlapping_names.append(body.name)
		var target: Vector2 = station.call("interaction_target") if station.has_method("interaction_target") else station.global_position
		push_error("Cannot reach %s at %s; overlapping=%s nearest=%s clear_path=%s target=%s nav_door=%s" % [
			node_name,
			mission.player.position,
			overlapping_names,
			mission.player.get_nearest_station().name if mission.player.get_nearest_station() != null else "none",
			mission.player._has_clear_interaction_path(station),
			target,
			mission.get_node("NavigationDoor").state,
		])
		failed = true
	if mission.player.is_station_in_range(station):
		var key := InputEventKey.new()
		key.device = InputEvent.DEVICE_ID_KEYBOARD
		key.keycode = KEY_E
		key.physical_keycode = KEY_E
		key.pressed = true
		Input.parse_input_event(key)
		await process_frame
		await process_frame
		var release := InputEventKey.new()
		release.device = InputEvent.DEVICE_ID_KEYBOARD
		release.keycode = KEY_E
		release.physical_keycode = KEY_E
		Input.parse_input_event(release)
		await process_frame


func _travel(point: Vector2, frames := 160) -> bool:
	var reached := false
	for _frame in range(frames):
		var delta: Vector2 = point - mission.player.position
		if delta.length() <= 3.0:
			reached = true
			break
		_toggle("move_left", delta.x < -2.0)
		_toggle("move_right", delta.x > 2.0)
		_toggle("move_up", delta.y < -2.0)
		_toggle("move_down", delta.y > 2.0)
		await physics_frame
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)
	return reached


func _toggle(action: String, pressed: bool) -> void:
	if pressed and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not pressed:
		Input.action_release(action)


func _wait_event(event: String) -> void:
	var deadline := Time.get_ticks_msec() + 6000
	while mission.training.guide.current_event() != event and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect(mission.training.guide.current_event() == event, "Expected %s, got %s at %s, door %s" % [event, mission.training.guide.current_event(), mission.player.position, mission.get_node("CommunicationsDoor").state])


func _wait_session() -> void:
	var deadline := Time.get_ticks_msec() + 6000
	while (mission.training.guide.session_id.is_empty() or mission.training.guide.mission_status != "available") and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect(not mission.training.guide.session_id.is_empty() and mission.training.guide.mission_status == "available", "Python did not provide an available session without starting the mission")


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failed = true
	push_error(message)


func _capture(name: String) -> void:
	if not capture:
		return
	await RenderingServer.frame_post_draw
	var directory := ProjectSettings.globalize_path("res://../../docs/verification/screenshots")
	var result := DirAccess.make_dir_recursive_absolute(directory)
	if result != OK:
		_expect(false, "Cannot create screenshot directory")
		return
	var image := root.get_texture().get_image()
	_expect(image.save_png(directory.path_join(name + ".png")) == OK, "Could not save " + name)
