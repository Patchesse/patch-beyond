extends SceneTree

const WORLD: PackedScene = preload("res://scenes/world/mission_control.tscn")
const DOOR = preload("res://scripts/facility_door.gd")
const LAYOUT_SCRIPT = preload("res://scripts/facility_layout.gd")

var _failed := false
var _mission: Node2D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var mission := WORLD.instantiate() as Node2D
	_mission = mission
	root.add_child(mission)
	await process_frame
	if mission.training._tutorial_mode == "welcome":
		mission.training._tutorial_exit.pressed.emit()
	if mission.game_menu.is_menu_open():
		mission.game_menu.close_menu()
	await process_frame
	var layout: Node = mission.get_node("FacilityLayout")
	var initial_route: PackedVector2Array = layout.call("navigation_path", Vector2(214, 470), Vector2(214, 460))
	_expect(not initial_route.is_empty(), "Mission Control destination did not have a walkable route")
	var telemetry_door := mission.get_node("TelemetryDoor") as Node2D
	var telemetry_route: PackedVector2Array = layout.call("navigation_path", Vector2(906, 264), Vector2(858, 129))
	_expect(not telemetry_route.is_empty(), "TLM-01 did not have a route from the south corridor")
	_expect(telemetry_door.get("state") == DOOR.State.CLOSED, "The telemetry door did not begin closed for route validation")
	_expect(not _path_reaches_door(telemetry_route, telemetry_door), "The route marker crossed the closed Telemetry Door")
	_expect(_path_respects_static_solids(telemetry_route, layout), "The TLM-01 route crossed a static wall or machine footprint")
	telemetry_door.interact()
	for _frame in range(26):
		await physics_frame
	_expect(telemetry_door.get("state") == DOOR.State.OPEN, "Opening the Telemetry Door did not update its physical state")
	var open_route: PackedVector2Array = layout.call("navigation_path", Vector2(906, 264), Vector2(858, 129))
	_expect(not open_route.is_empty() and _path_reaches_door(open_route, telemetry_door), "Opening the door did not recalculate a route through the available doorway")
	_expect(_path_respects_static_solids(open_route, layout), "The open-door route crossed a static wall or machine footprint")
	mission.terminal.visible = true
	mission.training._update_objective_route()
	_expect((layout.get("_route") as PackedVector2Array).is_empty(), "Route arrows remained visible while a workstation was open")
	mission.terminal.visible = false
	mission.queue_free()
	if _failed:
		quit(1)
	else:
		print("PASS: AStar route uses walkable facility geometry, stops at closed doors, updates when opened, and hides at workstations")
		quit(0)


func _path_reaches_door(path: PackedVector2Array, door: Node2D) -> bool:
	var size := Vector2(56.0, 18.0)
	if absf(sin(door.global_rotation)) > absf(cos(door.global_rotation)):
		size = Vector2(size.y, size.x)
	var footprint := Rect2(door.position - size * 0.5, size).grow(3.0)
	for point in path:
		if footprint.has_point(point):
			return true
	return false


func _path_respects_static_solids(path: PackedVector2Array, layout: Node) -> bool:
	var obstacles: Array = []
	for rect: Rect2 in LAYOUT_SCRIPT.SOLIDS.values():
		obstacles.append(rect)
	for rect: Rect2 in LAYOUT_SCRIPT.PATH_OBSTACLES.values():
		obstacles.append(rect)
	for point in path:
		for rect: Rect2 in obstacles:
			if rect.has_point(point):
				return false
	return true


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
