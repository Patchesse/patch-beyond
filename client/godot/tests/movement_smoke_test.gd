extends SceneTree

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const STATION_SCENE: PackedScene = preload("res://scenes/stations/mission_station.tscn")
const TERMINAL_SCENE: PackedScene = preload("res://scenes/ui/command_terminal.tscn")
const API_CLIENT_SCRIPT: Script = preload("res://scripts/api_client.gd")
const INPUT_MANAGER_SCRIPT: Script = preload("res://scripts/input_manager.gd")
const MOVE_FRAMES := 12

var _failed := false
var _interaction_station: Node
var _input_manager: PatchBeyondInputManager


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_input_manager = root.get_node_or_null("InputManager") as PatchBeyondInputManager
	if _input_manager == null:
		_input_manager = INPUT_MANAGER_SCRIPT.new() as PatchBeyondInputManager
		_input_manager.name = "InputManager"
		root.add_child(_input_manager)
	var world := Node2D.new()
	root.add_child(world)
	_add_test_walls(world)

	var player := PLAYER_SCENE.instantiate() as CharacterBody2D
	player.position = Vector2(480.0, 420.0)
	world.add_child(player)
	var api_client := API_CLIENT_SCRIPT.new() as Node
	api_client.name = "ApiClient"
	root.add_child(api_client)

	var terminal_station := STATION_SCENE.instantiate()
	terminal_station.set("station_id", "terminal")
	terminal_station.position = Vector2(260.0, 230.0)
	world.add_child(terminal_station)

	await process_frame
	await physics_frame
	_check_input_map()
	await _check_python_clock_independence(api_client, player)

	var cardinal_distance := await _check_key_moves(
		player, KEY_D, Vector2.RIGHT, "D"
	)
	await _check_key_moves(player, KEY_A, Vector2.LEFT, "A")
	await _check_key_moves(player, KEY_W, Vector2.UP, "W")
	await _check_key_moves(player, KEY_S, Vector2.DOWN, "S")
	await _check_key_moves(player, KEY_RIGHT, Vector2.RIGHT, "Right")
	await _check_key_moves(player, KEY_LEFT, Vector2.LEFT, "Left")
	await _check_key_moves(player, KEY_UP, Vector2.UP, "Up")
	await _check_key_moves(player, KEY_DOWN, Vector2.DOWN, "Down")
	await _check_diagonal(player, cardinal_distance)
	await _check_speed_modes(player)
	await _check_sustained_crouch(player)
	await _check_visual_jump(player)
	await _check_text_entry_focus(player)
	await _check_wall_collision(player)
	await _check_station_interaction(player, terminal_station)
	await _check_interface_recovery(world, player)

	if _failed:
		quit(1)
	else:
		print("PASS: input, movement, animation, walls, interaction, UI recovery, paused clock, Python API")
		quit(0)


func _check_input_map() -> void:
	for action in [
		"move_up", "move_down", "move_left", "move_right", "sprint", "crouch",
		"jump", "interact", "open_menu", "open_help", "open_mission",
		"open_telemetry", "open_terminal", "open_notebook", "toggle_simulation_pause",
	]:
		_expect(InputMap.has_action(action), "InputMap is missing action %s" % action)
	_expect_physical_key("move_up", KEY_W)
	_expect_physical_key("move_down", KEY_S)
	_expect_physical_key("move_left", KEY_A)
	_expect_physical_key("move_right", KEY_D)
	_expect_physical_key("move_up", KEY_UP)
	_expect_physical_key("move_down", KEY_DOWN)
	_expect_physical_key("move_left", KEY_LEFT)
	_expect_physical_key("move_right", KEY_RIGHT)
	_expect_physical_key("interact", KEY_E)
	_expect_physical_key("sprint", KEY_SHIFT)
	_expect_physical_key("crouch", KEY_CTRL)
	_expect_physical_key("jump", KEY_SPACE)
	_expect_physical_key("open_menu", KEY_ESCAPE)
	_expect_physical_key("open_help", KEY_F1)
	_expect_physical_key("open_mission", KEY_F2)
	_expect_physical_key("open_telemetry", KEY_F3)
	_expect_physical_key("open_terminal", KEY_F4)
	_expect_physical_key("open_notebook", KEY_F5)
	_expect_physical_key("toggle_simulation_pause", KEY_P)


func _check_python_clock_independence(api_client: Node, player: CharacterBody2D) -> void:
	var health := await _send_api_request(api_client, "health_check")
	_expect(bool(health.get("succeeded", false)), "Godot ApiClient could not reach Python /health")
	if not bool(health.get("succeeded", false)):
		return
	var reset := await _send_api_request(api_client, "reset_simulation")
	_expect(bool(reset.get("succeeded", false)), "Godot ApiClient could not reset the Python simulation")
	if not bool(reset.get("succeeded", false)):
		return
	var reset_payload: Dictionary = reset["payload"]
	var initial_state: Dictionary = reset_payload.get("state", {})
	var reset_simulation: Dictionary = initial_state.get("simulation", {})
	_expect(
		str(reset_simulation.get("status", "")) == "paused",
		"Python session should start paused"
	)
	_expect(not paused, "The Python clock pause must not pause the SceneTree")
	await _check_movement_while_clock_paused(player, "initially paused")

	var resume := await _send_api_request(api_client, "resume_simulation")
	_expect(bool(resume.get("succeeded", false)), "Godot ApiClient could not resume Python time")
	if not bool(resume.get("succeeded", false)):
		return
	var running_state: Dictionary = resume["payload"].get("simulation", {})
	_expect(str(running_state.get("status", "")) == "running", "Python clock did not resume")

	var pause := await _send_api_request(api_client, "pause_simulation")
	_expect(bool(pause.get("succeeded", false)), "Godot ApiClient could not pause Python time")
	if not bool(pause.get("succeeded", false)):
		return
	var paused_state: Dictionary = pause["payload"].get("simulation", {})
	_expect(str(paused_state.get("status", "")) == "paused", "Python clock did not pause")
	await _check_movement_while_clock_paused(player, "paused after resume")


func _check_movement_while_clock_paused(player: CharacterBody2D, label: String) -> void:
	player.global_position = Vector2(480.0, 420.0)
	player.velocity = Vector2.ZERO
	await physics_frame
	var start := player.global_position
	_send_physical_key(KEY_D, true)
	for _frame in range(MOVE_FRAMES):
		await physics_frame
	_send_physical_key(KEY_D, false)
	await physics_frame
	_expect(
		player.global_position.x > start.x,
		"Patchesse did not move while the scientific clock was %s" % label
	)


func _send_api_request(api_client: Node, method_name: String) -> Dictionary:
	var request_id := int(api_client.call(method_name))
	while true:
		var response: Array = await api_client.request_completed
		if int(response[0]) != request_id:
			continue
		return {
			"succeeded": bool(response[1]),
			"response_code": int(response[2]),
			"payload": response[3] as Dictionary,
			"error_message": str(response[4]),
		}
	return {}


func _check_key_moves(
	player: CharacterBody2D,
	key: Key,
	direction: Vector2,
	label: String
) -> float:
	player.velocity = Vector2.ZERO
	var placeholder := player.get_node("PatchessePlaceholder")
	var start := player.global_position
	_send_physical_key(key, true)
	await physics_frame
	var first_walk_frame := int(placeholder.get("_frame"))
	for _frame in range(MOVE_FRAMES):
		await physics_frame
	var walk_state := str(placeholder.get("motion_state"))
	var advanced_walk_frame := int(placeholder.get("_frame"))
	_send_physical_key(key, false)
	await physics_frame
	var movement := player.global_position - start
	_expect(
		walk_state.begins_with("walk_"),
		"%s did not enter a walking animation state" % label
	)
	_expect(
		advanced_walk_frame != first_walk_frame,
		"%s walking animation did not advance frames" % label
	)
	_expect(
		movement.dot(direction) > 5.0,
		"%s did not change Patchesse's position in direction %s (delta %s)" % [
			label, direction, movement
		]
	)
	return movement.length()


func _check_diagonal(player: CharacterBody2D, cardinal_distance: float) -> void:
	player.velocity = Vector2.ZERO
	var start := player.global_position
	_send_physical_key(KEY_W, true)
	_send_physical_key(KEY_D, true)
	await physics_frame
	_expect(
		Input.is_action_pressed("move_up") and Input.is_action_pressed("move_right"),
		"W+D did not activate both diagonal actions"
	)
	for _frame in range(MOVE_FRAMES):
		await physics_frame
	_send_physical_key(KEY_W, false)
	_send_physical_key(KEY_D, false)
	await physics_frame
	var movement := player.global_position - start
	_expect(movement.x > 0.0 and movement.y < 0.0, "Diagonal input moved in the wrong direction")
	_expect(
		absf(absf(movement.x) - absf(movement.y)) < 1.0,
		"Diagonal input was not evenly normalized: %s" % movement
	)
	_expect(
		absf(movement.length() - cardinal_distance) < cardinal_distance * 0.15,
		"Diagonal speed exceeded cardinal speed: diagonal=%s cardinal=%s" % [
			movement.length(), cardinal_distance
		]
	)


func _check_speed_modes(player: CharacterBody2D) -> void:
	var walk_distance := await _measure_mode_distance(player, [KEY_D], "walk")
	var sprint_distance := await _measure_mode_distance(
		player, [KEY_D, KEY_SHIFT], "sprint"
	)
	var crouch_distance := await _measure_mode_distance(
		player, [KEY_D, KEY_CTRL], "crouch"
	)
	var crouch_sprint_distance := await _measure_mode_distance(
		player, [KEY_D, KEY_CTRL, KEY_SHIFT], "crouch over sprint"
	)
	_expect(sprint_distance > walk_distance * 1.35, "Sprint did not increase movement speed")
	_expect(crouch_distance < walk_distance * 0.75, "Crouch did not reduce movement speed")
	_expect(
		absf(crouch_sprint_distance - crouch_distance) < walk_distance * 0.2,
		"Crouch must take priority over sprint"
	)


func _measure_mode_distance(player: CharacterBody2D, keys: Array[Key], label: String) -> float:
	player.global_position = Vector2(480.0, 420.0)
	player.velocity = Vector2.ZERO
	await physics_frame
	var start := player.global_position
	for key in keys:
		_send_physical_key(key, true)
	for _frame in range(MOVE_FRAMES):
		await physics_frame
	for key in keys:
		_send_physical_key(key, false)
	await physics_frame
	var distance := player.global_position.distance_to(start)
	_expect(distance > 1.0, "%s input did not move Patchesse" % label)
	return distance


func _check_sustained_crouch(player: CharacterBody2D) -> void:
	player.global_position = Vector2(480.0, 420.0)
	player.velocity = Vector2.ZERO
	player.set_controls_enabled(true)
	await physics_frame
	var start := player.global_position
	var placeholder := player.get_node("PatchessePlaceholder")
	_send_physical_key(KEY_CTRL, true)
	_send_physical_key(KEY_D, true)
	await physics_frame
	var observed_crouch_frames := 0
	var flicker_frames := 0
	var observed_modes: Array[String] = []
	var exceeded_crouch_speed := false
	var crouch_speed := float(player.get("crouch_speed"))
	for _frame in range(600):
		await physics_frame
		var mode := str(placeholder.get("motion_state"))
		if mode not in observed_modes:
			observed_modes.append(mode)
		if mode.begins_with("crouch_"):
			observed_crouch_frames += 1
		else:
			flicker_frames += 1
		if player.velocity.length() > crouch_speed + 1.0:
			exceeded_crouch_speed = true
	_send_physical_key(KEY_D, false)
	_send_physical_key(KEY_CTRL, false)
	await physics_frame
	await physics_frame
	_expect(
		observed_crouch_frames == 600 and flicker_frames == 0,
		"Crouch animation flickered while Ctrl stayed held: modes=%s held=%s controls=%s" % [observed_modes, Input.is_action_pressed("crouch"), player.get("_controls_enabled")]
	)
	_expect(not exceeded_crouch_speed, "Crouch speed exceeded its configured limit during a 10-second hold")
	_expect(player.global_position.distance_to(start) > 1.0, "Patchesse did not keep moving while Ctrl was held for 10 seconds")
	_expect(not bool(player.get("_was_crouching")), "Releasing Ctrl left crouch latched on")


func _check_visual_jump(player: CharacterBody2D) -> void:
	player.global_position = Vector2(480.0, 420.0)
	player.velocity = Vector2.ZERO
	await physics_frame
	var placeholder := player.get_node("PatchessePlaceholder")
	_send_physical_key(KEY_SPACE, true)
	await physics_frame
	await physics_frame
	var jump_state := str(placeholder.get("motion_state"))
	var jump_height := float(placeholder.get("_jump_height"))
	_expect(jump_state.begins_with("jump_"), "Space did not enter the visual jump state")
	_expect(jump_height > 0.0, "The visual jump did not rise above the floor")
	_send_physical_key(KEY_SPACE, false)
	for _frame in range(30):
		await physics_frame
	_expect(
		float(placeholder.get("_jump_height")) <= 0.0,
		"The visual jump did not return to floor level"
	)


func _check_text_entry_focus(player: CharacterBody2D) -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var entry := LineEdit.new()
	entry.position = Vector2(20.0, 20.0)
	entry.size = Vector2(300.0, 36.0)
	layer.add_child(entry)
	entry.grab_focus()
	await process_frame
	_expect(_input_manager.is_text_entry_focused(), "Text entry did not retain keyboard focus")
	player.global_position = Vector2(480.0, 420.0)
	player.velocity = Vector2.ZERO
	await physics_frame
	var start := player.global_position
	_send_physical_key(KEY_D, true)
	_send_physical_key(KEY_SPACE, true)
	_send_physical_key(KEY_P, true)
	for _frame in range(MOVE_FRAMES):
		await physics_frame
	_send_physical_key(KEY_D, false)
	_send_physical_key(KEY_SPACE, false)
	_send_physical_key(KEY_P, false)
	await physics_frame
	_expect(
		player.global_position.is_equal_approx(start),
		"Gameplay movement or jump input escaped a focused text field"
	)
	root.gui_release_focus()
	layer.queue_free()


func _check_wall_collision(player: CharacterBody2D) -> void:
	player.global_position = Vector2(900.0, 320.0)
	player.velocity = Vector2.ZERO
	await physics_frame
	_send_physical_key(KEY_D, true)
	for _frame in range(30):
		await physics_frame
	_send_physical_key(KEY_D, false)
	await physics_frame
	_expect(
		player.global_position.x <= 921.0,
		"Patchesse crossed the east wall: x=%s" % player.global_position.x
	)
	_expect(
		player.global_position.x > 910.0,
		"Patchesse did not approach the east wall: x=%s" % player.global_position.x
	)
	player.global_position = Vector2(480.0, 420.0)
	player.velocity = Vector2.ZERO
	await physics_frame


func _check_station_interaction(player: CharacterBody2D, station: Node) -> void:
	player.global_position = Vector2(300.0, 230.0)
	player.velocity = Vector2.ZERO
	var blocker := StaticBody2D.new()
	blocker.collision_layer = 1
	blocker.collision_mask = 0
	player.get_parent().add_child(blocker)
	_add_wall_shape(blocker, Vector2(280.0, 230.0), Vector2(8.0, 72.0))
	for _frame in range(3):
		await physics_frame
	_expect(not player.is_station_in_range(station), "A wall did not block nearby station interaction")
	blocker.queue_free()
	await physics_frame
	player.interaction_requested.connect(_on_interaction_requested)
	for _frame in range(3):
		await physics_frame
	var event := InputEventKey.new()
	event.device = InputEvent.DEVICE_ID_KEYBOARD
	event.physical_keycode = KEY_E
	event.keycode = KEY_E
	event.pressed = true
	_expect(event.is_action_pressed("interact"), "E did not match the interact action")
	player.call("_unhandled_input", event)
	_expect(_interaction_station == station, "E did not interact with the nearby terminal station")
	player.global_position = Vector2(480.0, 420.0)
	await physics_frame


func _check_interface_recovery(world: Node2D, player: CharacterBody2D) -> void:
	var terminal := TERMINAL_SCENE.instantiate() as Control
	world.add_child(terminal)
	terminal.visible = true
	terminal.close_requested.connect(_close_test_interface.bind(terminal, player))
	player.set_controls_enabled(false)
	var blocked_start := player.global_position
	_send_physical_key(KEY_D, true)
	for _frame in range(MOVE_FRAMES):
		await physics_frame
	_send_physical_key(KEY_D, false)
	_expect(
		player.global_position.is_equal_approx(blocked_start),
		"Patchesse moved while the terminal interface was open"
	)
	var close_button := terminal.get_node("Panel/Margin/Column/CloseButton") as Button
	close_button.pressed.emit()
	await process_frame
	_expect(not terminal.visible, "Close button did not hide the terminal interface")
	var recovered_start := player.global_position
	_send_physical_key(KEY_D, true)
	for _frame in range(MOVE_FRAMES):
		await physics_frame
	_send_physical_key(KEY_D, false)
	await physics_frame
	_expect(
		player.global_position.x > recovered_start.x,
		"Patchesse did not move after closing the interface"
	)


func _close_test_interface(terminal: Control, player: CharacterBody2D) -> void:
	terminal.visible = false
	player.set_controls_enabled(true)


func _on_interaction_requested(station: Node) -> void:
	_interaction_station = station


func _send_physical_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.device = InputEvent.DEVICE_ID_KEYBOARD
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _add_test_walls(world: Node2D) -> void:
	var walls := StaticBody2D.new()
	walls.collision_layer = 1
	walls.collision_mask = 1
	world.add_child(walls)
	_add_wall_shape(walls, Vector2(480.0, 16.0), Vector2(960.0, 32.0))
	_add_wall_shape(walls, Vector2(480.0, 624.0), Vector2(960.0, 32.0))
	_add_wall_shape(walls, Vector2(16.0, 320.0), Vector2(32.0, 576.0))
	_add_wall_shape(walls, Vector2(944.0, 320.0), Vector2(32.0, 576.0))


func _add_wall_shape(walls: StaticBody2D, position: Vector2, size: Vector2) -> void:
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	collision.shape = rectangle
	collision.position = position
	walls.add_child(collision)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)


func _expect_physical_key(action: String, key: Key) -> void:
	var found := false
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and event.physical_keycode == key:
			found = true
			break
	_expect(found, "%s is missing physical key %s" % [action, key])
