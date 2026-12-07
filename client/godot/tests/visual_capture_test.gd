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
	var game_menu := mission.get_node("UI/GameMenu") as MissionGameMenu
	var launch_actions: Dictionary = game_menu.get("_action_buttons")
	for action in ["tutorial", "start_training_mission", "controls", "settings", "quit"]:
		if not game_menu.is_menu_open() or not launch_actions.has(action):
			push_error("Launch menu is missing the %s action" % action)
			_failed = true
	if launch_actions.has("resume"):
		push_error("A fresh launch should not show Back to Game")
		_failed = true
	await _capture("launch-menu")
	(launch_actions.get("tutorial") as Button).pressed.emit()
	await process_frame
	if not mission.training.tutorial_active or mission.training.tutorial_index != 0:
		push_error("Start Tutorial did not begin with the first action lesson")
		_failed = true
	mission.training._tutorial_exit.pressed.emit()
	await process_frame
	mission.training.open_tutorial()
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
	mission._open_notebook()
	var notebook_panel := mission.notebook.find_child("OperationsNotebookPanel", true, false) as Control
	for size in WINDOWED_SIZES:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(size)
		for _frame in range(3):
			await process_frame
		var rect := notebook_panel.get_global_rect()
		var viewport := mission.get_viewport_rect().size
		if rect.position.x < -2.0 or rect.position.y < -2.0 or rect.end.x > viewport.x + 2.0 or rect.end.y > viewport.y + 2.0:
			push_error("Operations Notebook panel is outside the viewport at %s: %s" % [size, rect])
			_failed = true
		await _capture("notebook-%dx%d" % [size.x, size.y])
	mission._close_notebook()
	DisplayServer.window_set_size(WINDOWED_SIZES[0])
	for _frame in range(3):
		await process_frame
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
	if not station_label.visible:
		push_error("COM-01 is missing its canonical station sign")
		_failed = true
	var canonical_station_ids := {
		"Reception": "REC-01", "MissionDesk": "MCC-01", "ComputerStation": "COM-01",
		"NavigationDesk": "NAV-01", "TelemetryStation": "TLM-01", "EngineeringDesk": "ENG-01",
	}
	for station_name in canonical_station_ids:
		var station := mission.get_node(str(station_name)) as MissionStation
		var label := station.get_node("NameLabel") as Label
		if not label.visible or not label.text.begins_with(str(canonical_station_ids[station_name])):
			push_error("%s is missing its canonical visible station identity: %s" % [station_name, label.text])
			_failed = true
	var destination_marker: Label = mission.training.get("_marker")
	var mission_control_label := mission.get_node("MissionDesk/NameLabel") as Label
	if destination_marker.visible and destination_marker.get_global_rect().intersects(mission_control_label.get_global_rect()):
		push_error("Current MCC destination indicator overlaps the station sign")
		_failed = true
	var player := mission.get_node("Player") as Node2D
	player.global_position = Vector2(480.0, 362.0)
	for _frame in range(3):
		await physics_frame
	var prompt := hud.find_child("InteractionPrompt", true, false) as Label
	if prompt == null or prompt.text.is_empty():
		push_error("Could not show the real station proximity prompt")
		_failed = true
	else:
		var keycap := prompt.get_parent().get_child(0) as Control
		var keycap_rect := keycap.get_global_rect()
		if absf(keycap_rect.size.x - keycap_rect.size.y) > 1.0 or keycap_rect.size.x < 32.0 or keycap_rect.size.x > 36.0:
			push_error("Interaction keycap is not a 32–36 px square: %s" % keycap_rect.size)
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
	var station_names := {
		"navigation": "NavigationDesk", "engineering": "EngineeringDesk", "control": "MissionDesk",
	}
	for desk in ["navigation", "engineering", "control"]:
		var station := mission.get_node(station_names[desk]) as Node2D
		player.global_position = station.global_position + Vector2(0.0, 36.0)
		for _frame in range(3):
			await physics_frame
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
		if desk != "navigation":
			var earth_label: Label = visual_content.get("_earth_label")
			var phase_label: Label = visual_content.get("_phase_label")
			var probe_label: Label = visual_content.get("_spacecraft_label")
			if earth_label.get_global_rect().intersects(phase_label.get_global_rect()):
				push_error("%s Earth label overlaps the operational response status" % desk)
				_failed = true
			if probe_label.get_global_rect().intersects(phase_label.get_global_rect()):
				push_error("%s probe identifier overlaps the operational response status" % desk)
				_failed = true
		await _capture("workstation-" + desk)
		mission._close_station_panel()
	var terminal := mission.get_node("UI/CommandTerminal") as VirtualCommandTerminal
	terminal.visible = true
	var alternate_link := {
		"ground_station": "SIM-EARTH-001", "target": "SIM-SPACECRAFT-001",
		"distance_km": 432100.0, "one_way_s": 1.445, "processing_s": 0.375, "round_trip_s": 3.265,
	}
	var alternate_state := {
		"link": alternate_link, "simulation": {"status": "paused", "pending_event_count": 0, "time_scale": 1.0},
		"spacecraft": {"operational_status": "nominal"}, "commands": [],
	}
	terminal.update_training(alternate_state, "Connect the local Python simulator to read the modeled link.", true)
	await process_frame
	var signal_status: Label = terminal.get("_signal_monitor")
	var spacecraft_status: Control = terminal.get("_spacecraft_visualization")
	var link_monitor: Label = terminal.get("_link_monitor")
	for expected_value in ["432100.000 km", "1.445 s one way", "0.375 s processing", "3.265 s expected round trip"]:
		if not link_monitor.text.contains(expected_value):
			push_error("COM link monitor did not render the Python-provided timing value %s: %s" % [expected_value, link_monitor.text])
			_failed = true
	mission.training.guide.connected = true
	mission.training._state = alternate_state
	var alternate_nav: String = mission.training._desk_details("navigation")
	for expected_value in ["432100.000 km", "1.445 s", "0.375 s", "3.265 s"]:
		if not alternate_nav.contains(expected_value):
			push_error("NAV details did not render the Python-provided value %s: %s" % [expected_value, alternate_nav])
			_failed = true
	mission.training.guide.connected = false
	mission.training._state = {}
	if signal_status.get_parent() != spacecraft_status.get_parent():
		push_error("COM signal status and spacecraft visualization do not share the signal monitor layout")
		_failed = true
	if signal_status.get_global_rect().intersects(spacecraft_status.get_global_rect()):
		push_error("COM signal status overlaps the spacecraft visualization")
		_failed = true
	var earth_label: Label = spacecraft_status.get("_earth_label")
	var phase_label: Label = spacecraft_status.get("_phase_label")
	if earth_label.get_global_rect().intersects(phase_label.get_global_rect()):
		push_error("COM Earth label overlaps the response status")
		_failed = true
	await _capture("communications-workstation-offline")
	terminal.update_training({}, "", false)
	await process_frame
	await _capture("command-terminal-disconnected")
	terminal.visible = false
	var dashboard := mission.get_node("UI/TelemetryDashboard") as SimulatedTelemetryDashboard
	dashboard.visible = true
	mission.training._update_tutorial_view()
	if training_panel.visible:
		push_error("The tutorial overlay was not hidden over Telemetry")
		_failed = true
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
		var simulation_toggle := hud.find_child("SimulationDetailsToggle", true, false) as Button
		if simulation_toggle != null:
			simulation_toggle.pressed.emit()
			await process_frame
			var details_dialog := hud.find_child("SimulationDetailsDialog", true, false) as Control
			var details_panel := hud.find_child("SimulationDetailsPanel", true, false) as Control
			var details_scroll := hud.find_child("SimulationDetailsScroll", true, false) as ScrollContainer
			var viewport := hud.get_viewport_rect()
			if details_dialog == null or not details_dialog.visible or details_panel == null or details_scroll == null:
				push_error("Simulation Data and Controls did not open its dedicated panel")
				_failed = true
			elif details_panel.get_global_rect().position.x < 0.0 or details_panel.get_global_rect().position.y < 0.0 or details_panel.get_global_rect().end.x > viewport.size.x or details_panel.get_global_rect().end.y > viewport.size.y or details_scroll.get_global_rect().size.y < 160.0:
				push_error("Simulation Data and Controls is clipped at 1280 × 720")
				_failed = true
			for node_name in ["SimulationDetailsClock", "TimeScaleValue", "PendingEventsValue", "NextEventStatus"]:
				var value := hud.find_child(node_name, true, false) as Label
				if value == null or value.text.is_empty() or (node_name != "NextEventStatus" and value.text.contains("—")):
					push_error("Connected Simulation Data and Controls is missing %s" % node_name)
					_failed = true
			for node_name in ["PauseButton", "ResumeButton", "NextEventButton", "TimeScalePresets", "CustomTimeScale", "ApplyScaleButton"]:
				if hud.find_child(node_name, true, false) == null:
					push_error("Simulation Data and Controls is missing %s" % node_name)
					_failed = true
			var navigation_controls := hud.find_child("PanelNavigation", true, false) as Control
			if details_scroll != null and navigation_controls != null:
				details_scroll.scroll_vertical = int(details_scroll.get_v_scroll_bar().max_value)
				await process_frame
				if not navigation_controls.get_global_rect().intersects(details_scroll.get_global_rect()):
					push_error("Simulation Data and Controls did not scroll to its navigation controls")
					_failed = true
				details_scroll.scroll_vertical = 0
				await process_frame
			await _capture("simulation-data-and-controls")
			var close_details := hud.find_child("CloseSimulationDetailsButton", true, false) as Button
			if close_details == null:
				push_error("Simulation Data and Controls did not provide a close action")
				_failed = true
			else:
				close_details.pressed.emit()
				await process_frame
				if details_dialog.visible:
					push_error("Simulation Data and Controls did not close cleanly")
					_failed = true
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
	var footer := hud.find_child("ControlHintsBar", true, false) as Control
	if sidebar != null and footer != null and sidebar.get_global_rect().intersects(footer.get_global_rect()):
		push_error("Simulation sidebar overlaps the persistent controls bar at %s: sidebar=%s footer=%s" % [
			expected_size,
			sidebar.get_global_rect(),
			footer.get_global_rect(),
		])
		_failed = true
	if sidebar != null:
		for node_name in ["ConnectButton", "ClockSummary", "SimulationDetailsToggle"]:
			var control := sidebar.find_child(node_name, true, false) as Control
			if control != null and control.get_global_rect().end.y > sidebar.get_global_rect().end.y + 2.0:
				push_error("%s is clipped below the simulation sidebar at %s: control=%s sidebar=%s" % [
					node_name,
					expected_size,
					control.get_global_rect(),
					sidebar.get_global_rect(),
				])
				_failed = true
	var scroll := hud.find_child("SimulationDetailsScroll", true, false) as Control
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
	var error: int = image.save_png(path)
	for _attempt in range(2):
		if error == OK:
			break
		await process_frame
		error = image.save_png(path)
	if error != OK:
		push_error("Could not save screenshot %s: %s" % [path, error])
		_failed = true
		return
	print("CAPTURE: %s %s" % [file_name, image.get_size()])
