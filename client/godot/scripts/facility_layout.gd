extends Node2D

const CELL := 16
var _debug := false
var _walkable := AStarGrid2D.new()
var _route := PackedVector2Array()
var _door_script := preload("res://scripts/facility_door.gd")

# Rectangles use the same 1280 × 720 coordinates as the facility artwork.
# Rectangles describe solid footprints, leaving threshold and aisle space.
const SOLIDS := {
	"NorthExterior": Rect2(0, 0, 975, 32),
	"EastExterior": Rect2(946, 0, 30, 720),
	"SouthExterior": Rect2(0, 684, 975, 36),
	"WestExterior": Rect2(0, 0, 72, 720),
	"UpperWestWall": Rect2(78, 140, 425, 33),
	"UpperEastWall": Rect2(588, 140, 288, 33),
	"TelemetryDoorWest": Rect2(864, 166, 14, 64),
	"TelemetryDoorEast": Rect2(934, 166, 12, 64),
	"UpperWestConsole": Rect2(162, 66, 302, 76),
	"UpperEastConsole": Rect2(636, 59, 255, 50),
	"NorthRecess": Rect2(501, 25, 86, 51),
	"TelemetrySideWall": Rect2(581, 23, 18, 128),
	"NavigationDoorWest": Rect2(502, 120, 20, 45),
	"NavigationDoorEast": Rect2(578, 120, 16, 50),
	"MissionScreensFootprint": Rect2(206, 225, 529, 58),
	"COMConsole": Rect2(275, 283, 398, 61),
	"WestEquipment": Rect2(73, 182, 75, 290),
	"ReceptionWall": Rect2(143, 531, 309, 37),
	"EngineeringWall": Rect2(508, 526, 438, 36),
	"ReceptionDoorWest": Rect2(426, 564, 26, 61),
	"ReceptionDoorEast": Rect2(508, 557, 32, 79),
	"ReceptionDesk": Rect2(203, 604, 199, 43),
	"LabEquipment": Rect2(601, 570, 300, 60),
	"LabDivider": Rect2(539, 557, 22, 71),
	"AccessBoundary": Rect2(72, 523, 72, 35),
}

const PATH_OBSTACLES := {
	"MissionControlDesk": Rect2(160, 405, 48, 30),
	"NavigationDesk": Rect2(451, 89, 48, 30),
	"TelemetryStation": Rect2(796, 97, 48, 30),
	"EngineeringDesk": Rect2(706, 595, 48, 30),
}

const SIGNS := {
	Vector2(158, 650): "TRAINING AREA · REC-01 · COM →",
	Vector2(420, 496): "MAIN CORRIDOR · COM-01 →",
}

func _ready() -> void:
	var solids := StaticBody2D.new()
	solids.name = "SolidFootprints"
	solids.collision_layer = 1
	solids.collision_mask = 0
	add_child(solids)
	for obstacle_name: String in SOLIDS:
		var footprint: Rect2 = SOLIDS[obstacle_name]
		var obstacle := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		obstacle.name = obstacle_name
		rectangle.size = footprint.size
		obstacle.shape = rectangle
		obstacle.position = footprint.get_center()
		solids.add_child(obstacle)
	for location: Vector2 in SIGNS:
		var sign := Label.new()
		sign.position = location
		sign.text = SIGNS[location]
		sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sign.add_theme_font_size_override("font_size", 11)
		sign.add_theme_color_override("font_color", Color("eac16c"))
		sign.add_theme_color_override("font_shadow_color", Color("16212d"))
		sign.add_theme_constant_override("shadow_offset_y", 2)
		add_child(sign)
	_build_navigation_grid()


func _build_navigation_grid() -> void:
	_walkable.region = Rect2i(0, 0, 60, 45)
	_walkable.cell_size = Vector2(CELL, CELL)
	_walkable.offset = Vector2(CELL / 2.0, CELL / 2.0)
	_walkable.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_walkable.update()
	var obstacles: Array[Rect2] = []
	for rect: Rect2 in SOLIDS.values():
		obstacles.append(rect)
	for rect: Rect2 in PATH_OBSTACLES.values():
		obstacles.append(rect)
	for y in range(_walkable.region.size.y):
		for x in range(_walkable.region.size.x):
			var cell := Vector2i(x, y)
			var footprint := Rect2(_walkable.get_point_position(cell) - Vector2(8, 10), Vector2(16, 20))
			for obstacle: Rect2 in obstacles:
				if obstacle.intersects(footprint):
					_walkable.set_point_solid(cell)
					break


func navigation_path(start: Vector2, target: Vector2) -> PackedVector2Array:
	var start_id := _world_to_id(start)
	if not _walkable.is_in_boundsv(start_id):
		return PackedVector2Array()
	if _walkable.is_point_solid(start_id):
		start_id = _nearest_walkable_id(start, 5)
		if start_id.x < 0:
			return PackedVector2Array()
	var target_id := _world_to_id(target)
	var best_path: Array[Vector2i] = []
	var best_distance := INF
	for radius in range(0, 9):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if radius > 0 and maxi(absi(dx), absi(dy)) != radius:
					continue
				var candidate := target_id + Vector2i(dx, dy)
				if not _walkable.is_in_boundsv(candidate) or _walkable.is_point_solid(candidate):
					continue
				var candidate_path := _walkable.get_id_path(start_id, candidate)
				if candidate_path.is_empty():
					continue
				var endpoint := _walkable.get_point_position(candidate)
				var score := endpoint.distance_squared_to(target) + float(candidate_path.size()) * 0.01
				if score < best_distance:
					best_distance = score
					best_path = candidate_path
		if not best_path.is_empty():
			break
	var points := PackedVector2Array()
	for id in best_path:
		points.append(_walkable.get_point_position(id))
	return _stop_before_closed_door(points)


func set_navigation_route(start: Vector2, target: Vector2) -> void:
	_route = navigation_path(start, target)
	queue_redraw()


func clear_navigation_route() -> void:
	if _route.is_empty():
		return
	_route.clear()
	queue_redraw()


func _world_to_id(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.y / CELL))


func _nearest_walkable_id(point: Vector2, radius_limit: int) -> Vector2i:
	var origin := _world_to_id(point)
	for radius in range(1, radius_limit + 1):
		var best := Vector2i(-1, -1)
		var best_distance := INF
		for y in range(-radius, radius + 1):
			for x in range(-radius, radius + 1):
				if maxi(absi(x), absi(y)) != radius:
					continue
				var candidate := origin + Vector2i(x, y)
				if not _walkable.is_in_boundsv(candidate) or _walkable.is_point_solid(candidate):
					continue
				var distance := _walkable.get_point_position(candidate).distance_squared_to(point)
				if distance < best_distance:
					best = candidate
					best_distance = distance
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


func _stop_before_closed_door(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() < 2:
		return points
	for node_name in ["CommunicationsDoor", "TelemetryDoor", "NavigationDoor", "EngineeringDoor"]:
		var door := get_parent().get_node(node_name) as StaticBody2D
		if int(door.get("state")) == _door_script.State.OPEN:
			continue
		var size := Vector2(56.0, 18.0)
		if absf(sin(door.global_rotation)) > absf(cos(door.global_rotation)):
			size = Vector2(size.y, size.x)
		var footprint := Rect2(door.position - size * 0.5, size).grow(3.0)
		for index in range(points.size()):
			if not footprint.has_point(points[index]):
				continue
			return points.slice(0, maxi(1, index))
	return points


func _unhandled_key_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F8:
		_debug = not _debug
		z_index = 5 if _debug else 0
		queue_redraw()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if _route.size() > 2:
		for index in range(1, _route.size() - 1, 2):
			var previous := _route[index - 1]
			var point := _route[index]
			var following := _route[index + 1]
			var direction := (following - previous).normalized()
			var perpendicular := Vector2(-direction.y, direction.x)
			draw_circle(point, 2.0, Color("62dceb", 0.58))
			draw_line(point - direction * 4.0 - perpendicular * 3.0, point + direction * 2.0, Color("62dceb", 0.82), 1.5)
			draw_line(point - direction * 4.0 + perpendicular * 3.0, point + direction * 2.0, Color("62dceb", 0.82), 1.5)
	if not _debug:
		return
	for y in range(_walkable.region.size.y):
		for x in range(_walkable.region.size.x):
			var point := Vector2i(x, y)
			if not _walkable.is_point_solid(point):
				draw_circle(_walkable.get_point_position(point), 1.4, Color(0.3, 0.9, 0.4, 0.62))
	for rect: Rect2 in SOLIDS.values():
		draw_rect(rect, Color(1.0, 0.2, 0.22, 0.32))
		draw_rect(rect, Color("f28c8c"), false, 1.0)
	for node_name in ["CommunicationsDoor", "TelemetryDoor", "NavigationDoor", "EngineeringDoor"]:
		var door := get_parent().get_node(node_name) as StaticBody2D
		var half_size := Vector2(9, 28) if absf(door.rotation) > 1.0 else Vector2(28, 9)
		var rect := Rect2(door.position - half_size, half_size * 2)
		if door.collision_layer & 1:
			draw_rect(rect, Color("eac16c"), false, 2.0)


func _process(_delta: float) -> void:
	if _debug:
		queue_redraw()
