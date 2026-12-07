extends SceneTree

const MAIN_SCENE: PackedScene = preload("res://scenes/world/mission_control.tscn")

var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var input_manager := root.get_node_or_null("InputManager") as PatchBeyondInputManager
	if input_manager != null:
		input_manager.set("_config_path", OS.get_environment("TEMP").path_join("patch-beyond-location-settings.cfg"))
	var mission := MAIN_SCENE.instantiate() as Node2D
	root.add_child(mission)
	await process_frame
	await physics_frame
	var training = mission.training
	var player: PatchessePlayer = mission.get_node("Player")
	var tutorial_panel: Control = training.get("_tutorial_panel")
	training.tutorial_active = true
	training.tutorial_index = 0
	training.set("_tutorial_mode", "lesson")
	training.call("_update_tutorial_view")
	var action: GuidedAction = training.current_guided_action()
	_expect(action.is_valid() and action.id == "tutorial.movement", "GuidedAction did not expose a stable tutorial action")
	_expect(tutorial_panel.mouse_filter == Control.MOUSE_FILTER_PASS, "Tutorial guidance background intercepted clicks")

	var mission_desk := mission.get_node("MissionDesk") as Node2D
	await _place_near_station(player, mission_desk)
	training._open_desk("control")
	_expect(training.workstation.visible, "The physically reachable MCC workstation did not open")
	_expect(not tutorial_panel.visible, "The tutorial panel remained over the workstation")
	var guidance_strip: Label = training.workstation.find_child("GuidedActionText", true, false)
	_expect(guidance_strip != null and guidance_strip.text.contains("CURRENT ACTION"), "The workstation did not embed its current action guidance")
	var station_action := training.workstation.find_child("StationActionButton", true, false) as Control
	var indicator := training.get("_guided_indicator") as GuidedActionIndicator
	var workstation_action: GuidedAction = training.current_guided_action()
	_expect(station_action != null and indicator != null, "The active MCC action or guided indicator was missing")
	if station_action != null and indicator != null:
		_expect(indicator.get("_target") == station_action and indicator.visible, "Guidance did not point to the actual MCC action button")
		_expect(indicator.mouse_filter == Control.MOUSE_FILTER_IGNORE, "The guided indicator intercepted input")
		_expect(workstation_action.control_target_path == mission.get_path_to(station_action), "GuidedAction did not expose the stable MCC control path")
	if input_manager != null and indicator != null:
		input_manager.set_reduced_motion_enabled(true)
		_expect(bool(indicator.get("_reduced_motion")), "Reduced-motion setting did not switch the indicator to static mode")
		input_manager.set_reduced_motion_enabled(false)
	mission._close_station_panel()
	_expect(tutorial_panel.visible, "Tutorial guidance did not return after closing the workstation")
	if indicator != null:
		_expect(not indicator.visible, "The UI target highlight remained after closing its workstation")

	var telemetry_station := mission.get_node("TelemetryStation") as Node2D
	training.guide.mission_status = "active"
	training.guide.current_objective_id = "receive-response"
	training.guide._evidence = {"receive-response": ["response"]}
	await _place_near_station(player, telemetry_station)
	_expect(not training._event_station_authorized("response"), "The COM-01 response action was authorized from TLM-01")
	await _place_near_station(player, mission_desk)
	mission._request_terminal_access()
	_expect(not mission.terminal.visible, "F4 opened COM-01 while Patchesse was away from the station")
	mission._request_telemetry_access()
	_expect(not mission.dashboard.visible, "The step-6 inspection was allowed away from TLM-01")

	var computer_station := mission.get_node("ComputerStation") as Node2D
	await _place_near_station(player, computer_station)
	_expect(training._event_station_authorized("response"), "The COM-01 response action was rejected while in range")
	mission._request_terminal_access()
	_expect(mission.terminal.visible, "F4 did not open the terminal while Patchesse was at COM-01")
	_expect(not tutorial_panel.visible, "The tutorial panel obscured the terminal")
	mission._close_station_panel()

	await _place_near_station(player, telemetry_station)
	mission._open_dashboard()
	_expect(mission.dashboard.visible, "Telemetry did not open at TLM-01")
	_expect(not tutorial_panel.visible, "The tutorial panel obscured the telemetry dashboard")
	var telemetry_guidance: Label = mission.dashboard.get("_guidance")
	_expect(telemetry_guidance != null and telemetry_guidance.text.contains("Move with"), "Telemetry did not synchronize to the active tutorial GuidedAction")
	mission.dashboard.close_requested.emit()
	mission._close_station_panel()
	await _place_near_station(player, mission_desk)
	training.guide.mission_status = "completed"
	training.guide.current_objective_id = ""
	training._telemetry_received = true
	mission._request_telemetry_access()
	_expect(mission.dashboard.visible, "Previously received telemetry could not be reviewed globally after mission completion")
	mission._close_station_panel()

	mission.queue_free()
	await process_frame
	if _failed:
		quit(1)
	else:
		print("PASS: station authorization, contextual guidance target, static motion option, UI layering, COM/TLM access")
		quit(0)


func _place_near_station(player: PatchessePlayer, station: Node2D) -> void:
	player.global_position = station.global_position + Vector2(0.0, 36.0)
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await physics_frame


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
