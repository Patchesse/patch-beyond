extends SceneTree

const WORLD = preload("res://scenes/world/mission_control.tscn")
const DOOR = preload("res://scripts/facility_door.gd")
var mission: Node2D
var failed := false
var capture := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	mission = WORLD.instantiate()
	root.add_child(mission)
	await process_frame
	capture = "--capture-training" in OS.get_cmdline_user_args()
	var training = mission.training
	var guide = training.guide
	var door = mission.get_node("CommunicationsDoor")
	var sidebar := mission.hud.find_child("SimulationSidebar", true, false) as Control
	var toggle := mission.hud.find_child("SidebarToggleButton", true, false) as Button
	toggle.pressed.emit()
	_expect(not sidebar.visible, "Mission guide did not collapse")
	toggle.pressed.emit()
	_expect(sidebar.visible, "Mission guide did not expand")
	mission.game_menu.open_view("settings")
	mission.game_menu._back_to_game.pressed.emit()
	_expect(not mission.game_menu.visible and mission.player._controls_enabled, "Back to Game did not restore exploration")
	var start: Vector2 = mission.player.position
	await _travel(start + Vector2(18, 0))
	_expect(mission.player.position.x > start.x + 10, "Back to Game left the player unable to move")
	_expect(door.state == DOOR.State.LOCKED, "COM door is initially restricted")
	await _capture("training-reception")
	mission._connect_to_api()
	await _wait_step("briefing")
	await _interact_at(Vector2(343, 665), "Reception")
	_expect(training.workstation.visible, "E did not open the reception workstation")
	training.workstation.action_selected.emit("briefing")
	mission._close_station_panel()
	await _travel(Vector2(478, 658))
	await _interact_at(Vector2(515, 656), "EngineeringDoor")
	for frame in range(24):
		await physics_frame
	await _interact_at(Vector2(730, 655), "EngineeringDesk")
	_expect(training.workstation.visible and training._current_desk == "engineering", "Engineering was not accessible through its doorway")
	await _capture("training-eng-connected")
	mission._close_station_panel()
	await _travel(Vector2(478, 656))
	await _travel(Vector2(480, 648))
	await _travel(Vector2(480, 630))
	_expect(guide.current().get("event") == "door_open", "Door approach must be verified")
	await _capture("training-door-closed")
	var stopped := await _travel(Vector2(480, 575), 70)
	_expect(not stopped and mission.player.position.y > 607, "Closed door passed through")
	Input.action_press("sprint")
	Input.action_press("jump")
	stopped = await _travel(Vector2(480, 575), 24)
	Input.action_release("sprint")
	Input.action_release("jump")
	_expect(not stopped and mission.player.position.y > 607, "Sprint or jump crossed the closed door")
	await _interact_at(mission.player.position, "CommunicationsDoor")
	await _wait_step("com_near")
	await _capture("training-door-open")
	await _travel(Vector2(480, 598))
	door.interact()
	_expect(door.state == DOOR.State.OPEN, "Door closed on an occupied threshold")
	await _travel(Vector2(480, 417))
	door.interact()
	for frame in range(24):
		await physics_frame
	_expect(door.state == DOOR.State.CLOSED, "Door did not close when the threshold was clear")
	stopped = await _travel(Vector2(480, 311), 65)
	_expect(not stopped and mission.player.position.y >= 352, "Patchesse walked over the COM console")
	await _interact_at(Vector2(480, 364), "ComputerStation")
	await _wait_step("link_read")
	await _capture("training-com")
	mission.terminal.acknowledge_link.emit()
	await _wait_step("status_command")
	var entry := mission.terminal.get_node("Panel/Margin/Column/Entry") as LineEdit
	mission.terminal._insert.pressed.emit()
	_expect(entry.text == "get_state", "Insert did not populate the supported status command")
	_expect(guide.current().get("event") == "status_command", "Inserting a command submitted it")
	entry.text_submitted.emit(entry.text)
	await _wait_step("status_response")
	for frame in range(3):
		mission.terminal.next_event_requested.emit()
		await create_timer(0.15).timeout
	await _wait_step("command")
	mission.terminal.get_node("Panel/Margin/Column/Entry").text_submitted.emit("request_telemetry")
	await _wait_step("arrival")
	for next in ["processing", "response", "telemetry"]:
		mission.terminal.next_event_requested.emit()
		await _wait_step(next)
	var record: Dictionary = guide.command_record
	_expect(is_equal_approx(float(record.get("response_time_s", -1)) - float(record.get("submission_time_s", 0)), 2.25), "Round trip differs from the modeled 2.25 s")
	mission._close_station_panel()
	await _travel(Vector2(735, 391))
	await _travel(Vector2(906, 264))
	await _interact_at(Vector2(906, 226), "TelemetryDoor")
	for frame in range(26):
		await physics_frame
	await _travel(Vector2(906, 125))
	await _interact_at(Vector2(867, 126), "TelemetryStation")
	await _wait_step("interpret")
	await _capture("training-telemetry")
	mission.dashboard.interpretation_selected.emit("failed")
	_expect(guide.current().get("event") == "interpret", "Incorrect answer advanced the guide")
	mission.dashboard.interpretation_selected.emit("nominal")
	await _wait_step("review")
	mission._close_station_panel()
	await _travel(Vector2(906, 125))
	await _travel(Vector2(906, 390))
	await _travel(Vector2(230, 420), 340)
	await _interact_at(Vector2(228, 420), "MissionDesk")
	await _wait_step("complete")
	training.workstation.action_selected.emit("complete")
	_expect(guide.current().is_empty(), "Training did not finish")
	await _capture("training-complete")
	mission._close_station_panel()
	await _travel(Vector2(764, 407), 260)
	await _travel(Vector2(764, 188))
	await _travel(Vector2(550, 188))
	await _interact_at(Vector2(550, 165), "NavigationDoor")
	for frame in range(24):
		await physics_frame
	await _travel(Vector2(550, 114))
	await _interact_at(Vector2(516, 114), "NavigationDesk")
	_expect(training.workstation.visible and training.workstation._navigation.visible, "NAV did not open the schematic")
	var plot = training.workstation._navigation.get_child(0)
	var plot_controls = training.workstation._navigation.get_child(1)
	plot_controls.get_child(0).pressed.emit()
	plot_controls.get_child(3).pressed.emit()
	plot_controls.get_child(4).select(0)
	plot_controls.get_child(4).item_selected.emit(0)
	_expect(plot._zoom > 1.0 and plot._offset > 0.0 and plot._selected == 0, "NAV controls did not alter the schematic")
	await _capture("training-nav-connected")
	mission._on_menu_action("reset_simulation")
	await _wait_step("briefing")
	if not failed:
		print("PASS: real traversal, threshold collision and occupancy, 18 guided steps, status response, telemetry round trip, interpretation, reset")
	quit(1 if failed else 0)

func _interact_at(point: Vector2, node_name: String) -> void:
	await _travel(point)
	for frame in range(3):
		await physics_frame
	var station: Node = mission.get_node(node_name)
	_expect(mission.player.is_station_in_range(station), "Cannot reach %s at %s" % [node_name, mission.player.position])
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
	for frame in range(frames):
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

func _wait_step(event: String) -> void:
	var deadline := Time.get_ticks_msec() + 3800
	while mission.training.guide.current().get("event") != event and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect(mission.training.guide.current().get("event") == event, "Expected %s, got %s at %s, door %s" % [event, mission.training.guide.current().get("event"), mission.player.position, mission.get_node("CommunicationsDoor").state])

func _expect(condition: bool, message: String) -> void:
	if not condition:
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
