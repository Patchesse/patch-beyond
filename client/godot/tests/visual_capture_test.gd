extends SceneTree

const MAIN_SCENE: PackedScene = preload("res://scenes/world/mission_control.tscn")
const WINDOWED_SIZES := [
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]

var _failed := false
var _output_directory := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_output_directory = ProjectSettings.globalize_path("res://../../docs/verification/screenshots")
	var directory_error := DirAccess.make_dir_recursive_absolute(_output_directory)
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		push_error("Could not create screenshot directory: %s" % _output_directory)
		quit(1)
		return
	var preferences_path := OS.get_environment("TEMP").path_join("patch-beyond-visual-tutorial.cfg")
	OS.set_environment("PATCH_BEYOND_TUTORIAL_PATH", preferences_path)
	var preferences := ConfigFile.new()
	preferences.set_value("tutorial", "first_prompt_seen", false)
	preferences.save(preferences_path)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(WINDOWED_SIZES[0])
	var mission := MAIN_SCENE.instantiate() as Node2D
	root.add_child(mission)
	for _frame in range(4):
		await process_frame
	var training_panel := mission.training._tutorial_panel as Control
	if mission.training._tutorial_mode != "welcome" or not training_panel.visible:
		push_error("First-launch tutorial welcome panel did not appear for the visual capture")
		_failed = true
	for size in WINDOWED_SIZES:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(size)
		for _frame in range(3):
			await process_frame
		var panel_rect := training_panel.get_global_rect()
		var viewport_size := mission.get_viewport_rect().size
		if panel_rect.position.x < -2.0 or panel_rect.position.y < -2.0 or panel_rect.end.x > viewport_size.x + 2.0 or panel_rect.end.y > viewport_size.y + 2.0:
			push_error("First-launch tutorial panel is outside the viewport at %s: %s" % [size, panel_rect])
			_failed = true
		await _capture("tutorial-welcome-%dx%d" % [size.x, size.y])
		mission.training._tutorial_exit.pressed.emit()
		await process_frame
		if size != WINDOWED_SIZES.back():
			mission.training.open_tutorial()
			await process_frame
	mission.training._tutorial_exit.pressed.emit()
	await process_frame
	var hud := mission.get_node("UI/MissionHUD") as MissionControlHud
	for size in WINDOWED_SIZES:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(size)
		for _frame in range(3):
			await process_frame
		_check_layout(hud, size)
		await _capture("main-windowed-%dx%d" % [size.x, size.y])
	DisplayServer.window_set_size(WINDOWED_SIZES[0])
	for _frame in range(3):
		await process_frame
	var game_menu := mission.get_node("UI/GameMenu") as MissionGameMenu
	hud.set_mission_progress({
		"mission_title": "Centro de comunicaciones y operaciones científicas",
		"current_objective": "Recibir e interpretar telemetría",
		"current_station": "TLM-01",
		"current_event": "telemetry",
		"required_completed": 5,
		"required_total": 8,
		"optional_completed": 0,
		"optional_total": 1,
		"mission_status": "active",
	}, "Consulta la estación de telecomunicaciones para inspeccionar la propagación de señales y comprender el tiempo de respuesta en el escenario simulado.".repeat(3))
	await process_frame
	_check_layout(hud, WINDOWED_SIZES[0])
	await _capture("training-long-copy-layout")
	mission.training._render()
	var hud_resume_duplicate := game_menu.find_child("ResumeButton", true, false)
	if hud_resume_duplicate != null:
		push_error("Game menu contains a duplicate persistent Resume button")
		_failed = true
	var terminal_station := mission.get_node("ComputerStation") as MissionStation
	var station_label := terminal_station.get_node("NameLabel") as Label
	if station_label.visible:
		push_error("Operations-console label should not overlap Patchesse at interaction range")
		_failed = true
	var player := mission.get_node("Player") as Node2D
	player.global_position = Vector2(480.0, 362.0)
	for _frame in range(3):
		await physics_frame
	var prompt := hud.find_child("InteractionPrompt", true, false) as Label
	if prompt == null or prompt.text.is_empty():
		push_error("Could not show the real station proximity prompt")
		_failed = true
	await _capture("interaction-prompt")
	player.global_position = Vector2(480.0, 430.0)
	for _frame in range(3):
		await physics_frame
	game_menu.open_view("menu")
	await process_frame
	await _capture("game-menu")
	game_menu.open_view("controls")
	await process_frame
	await _capture("controls-settings")
	game_menu.open_view("settings")
	await process_frame
	await _capture("display-settings")
	game_menu.open_view("help")
	await process_frame
	await _capture("help-view")
	game_menu.close_menu()
	for desk in ["navigation", "engineering", "control"]:
		mission.training._open_desk(desk)
		await process_frame
		var workstation: Control = mission.training.workstation
		var operation_heading: Label = workstation.get("_operation_heading")
		var operation_body: Label = workstation.get("_body")
		var visual_heading: Label = workstation.get("_visual_heading")
		var visual_content: Control = workstation.get("_schematic") if desk == "navigation" else workstation.get("_spacecraft")
		if operation_body.text.is_empty() or operation_body.get_global_rect().size.y < 20.0:
			push_error("%s operation instructions are not visible" % desk)
			_failed = true
		if operation_heading.get_global_rect().intersects(operation_body.get_global_rect()):
			push_error("%s operation heading overlaps its instructions" % desk)
			_failed = true
		if visual_heading.get_global_rect().intersects(visual_content.get_global_rect()):
			push_error("%s visualization heading overlaps the graphic" % desk)
			_failed = true
		await _capture("workstation-" + desk)
		mission._close_station_panel()
	var terminal := mission.get_node("UI/CommandTerminal") as VirtualCommandTerminal
	terminal.visible = true
	terminal.update_training({}, "Connect the local Python simulator to read the modeled link.", true, "")
	await process_frame
	var signal_status: Label = terminal.get("_signal_monitor")
	var spacecraft_status: Control = terminal.get("_spacecraft_visualization")
	if signal_status.get_parent() != spacecraft_status.get_parent():
		push_error("COM signal status and spacecraft visualization do not share the signal monitor layout")
		_failed = true
	if signal_status.get_global_rect().intersects(spacecraft_status.get_global_rect()):
		push_error("COM signal status overlaps the spacecraft visualization")
		_failed = true
	await _capture("communications-workstation-offline")
	terminal.update_training({}, "", false, "")
	await process_frame
	await _capture("command-terminal-disconnected")
	terminal.visible = false
	var dashboard := mission.get_node("UI/TelemetryDashboard") as SimulatedTelemetryDashboard
	dashboard.visible = true
	await process_frame
	await _capture("telemetry-empty")
	dashboard.visible = false
	game_menu.open_view("menu")
	await process_frame
	game_menu.call("_on_menu_action", "confirm_reset")
	await process_frame
	await _capture("reset-confirmation")
	game_menu.find_child("ResetConfirmation", true, false).hide()
	game_menu.close_menu()
	var api_client := root.get_node_or_null("ApiClient") as PatchBeyondApiClient
	if api_client != null and not api_client.has_session():
		var connect_button := hud.find_child("ConnectButton", true, false) as Button
		connect_button.pressed.emit()
		for _frame in range(240):
			if api_client.has_session():
				break
			await process_frame
	if api_client != null and api_client.has_session():
		for _frame in range(3):
			await process_frame
		await _capture("main-api-connected")
	else:
		print("SKIP: connected HUD screenshot (local API unavailable or session already active)")
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	for _frame in range(4):
		await process_frame
	await _capture("main-fullscreen-current-display")
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	for _frame in range(2):
		await process_frame
	if _failed:
		quit(1)
	else:
		print("PASS: captured 5 windowed sizes, full screen, menu, controls, settings, terminal, telemetry, and reset dialog")
		quit(0)


func _check_layout(hud: Control, expected_size: Vector2i) -> void:
	var actual_size := DisplayServer.window_get_size()
	print("LAYOUT: requested=%s actual_window=%s viewport=%s" % [
		expected_size,
		actual_size,
		hud.get_viewport_rect().size,
	])
	for node_name in ["PersistentHUD", "SimulationSidebar", "ControlHintsBar"]:
		var control := hud.find_child(node_name, true, false) as Control
		if control == null:
			push_error("Missing layout region: %s" % node_name)
			_failed = true
			continue
		var rect := control.get_global_rect()
		var view_size := hud.get_viewport_rect().size
		if rect.position.x < -2.0 or rect.position.y < -2.0 or rect.end.x > view_size.x + 2.0 or rect.end.y > view_size.y + 2.0:
			push_error("%s is outside the viewport at %s: %s" % [node_name, expected_size, rect])
			_failed = true
	var sidebar := hud.find_child("SimulationSidebar", true, false) as Control
	var scroll := hud.find_child("SimulationSidebarScroll", true, false) as Control
	if sidebar != null and scroll != null:
		for node_name in ["MissionMetrics", "SimulationActions", "PanelNavigation"]:
			var grid := hud.find_child(node_name, true, false) as Control
			if grid != null and grid.get_global_rect().end.x > scroll.get_global_rect().end.x + 2.0:
				push_error("%s overflows the simulation panel at %s: grid=%s scroll=%s" % [
					node_name,
					expected_size,
					grid.get_global_rect(),
					scroll.get_global_rect(),
				])
				_failed = true


func _capture(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.is_empty():
		push_error("Viewport capture was empty: %s" % file_name)
		_failed = true
		return
	var path := _output_directory.path_join("%s.png" % file_name)
	var error := image.save_png(path)
	if error != OK:
		push_error("Could not save screenshot %s: %s" % [path, error])
		_failed = true
		return
	print("CAPTURE: %s %s" % [file_name, image.get_size()])
