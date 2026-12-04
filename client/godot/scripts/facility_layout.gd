extends Node2D

const CELL := 16
var _debug := false
var _walkable := AStarGrid2D.new()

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

const SIGNS := {
	Vector2(158, 650): "RECEPTION   ·   COM →",
	Vector2(420, 496): "↑ COMMUNICATIONS",
	Vector2(128, 398): "MISSION CONTROL",
	Vector2(466, 79): "NAV",
	Vector2(727, 641): "ENGINEERING",
	Vector2(826, 241): "↑ TELEMETRY",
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
	if OS.is_debug_build():
		_walkable.region = Rect2i(0, 0, 60, 45)
		_walkable.cell_size = Vector2(CELL, CELL)
		_walkable.offset = Vector2(CELL / 2.0, CELL / 2.0)
		_walkable.update()
		for y in range(_walkable.region.size.y):
			for x in range(_walkable.region.size.x):
				var cell := Vector2i(x, y)
				var footprint := Rect2(_walkable.get_point_position(cell) - Vector2(8, 10), Vector2(16, 20))
				for rect: Rect2 in SOLIDS.values():
					if rect.intersects(footprint):
						_walkable.set_point_solid(cell)
						break


func _unhandled_key_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F8:
		_debug = not _debug
		z_index = 5 if _debug else 0
		queue_redraw()
		get_viewport().set_input_as_handled()


func _draw() -> void:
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
