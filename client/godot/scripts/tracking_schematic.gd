extends Control
class_name TrackingSchematic

var _zoom := 1.0
var _offset := 0.0
var _selected := 1
var _spacecraft_id := "Training spacecraft"
var _distance_km := 0.0
var _one_way_s := 0.0
var _epoch_s := 0.0
var _default_zoom := 1.0
var _default_offset := 0.0
var _default_target := 1


func _ready() -> void:
	custom_minimum_size.y = 152
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func set_mission_data(identity: String, link: Dictionary, state: Dictionary) -> void:
	_spacecraft_id = identity
	_distance_km = float(link.get("distance_km", 0.0))
	_one_way_s = float(link.get("one_way_s", 0.0))
	_epoch_s = float(state.get("simulation", {}).get("current_time_s", 0.0))
	queue_redraw()


func adjust_zoom(multiplier: float) -> void:
	_zoom = clampf(_zoom * multiplier, 0.75, 2.0)
	queue_redraw()


func pan(direction: float) -> void:
	_offset = clampf(_offset + direction * 24, -72, 72)
	queue_redraw()


func select_target(index: int) -> void:
	_selected = index
	queue_redraw()


func reset_view() -> void:
	_zoom = _default_zoom
	_offset = _default_offset
	_selected = _default_target
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("141f22"))
	var y := size.y * 0.46
	var center := size.x / 2.0 + _offset
	var half_span := size.x * 0.22 * _zoom
	var origin := Vector2(center - half_span, y)
	var target := Vector2(center + half_span, y)
	draw_line(Vector2(16, y), Vector2(size.x - 16, y), Color("55636b"), 1.0)
	draw_dashed_line(origin, target, Color("62dceb"), 2.0, 7.0)
	draw_circle(origin, 8.0, Color("62dceb"))
	draw_circle(target, 8.0, Color("eac16c"))
	draw_arc(origin if _selected == 0 else target, 13.0, 0.0, TAU, 24, Color.WHITE, 1.0)
	var font := get_theme_default_font()
	draw_string(font, Vector2(14, 20), "Schematic visualization — not to scale", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("94a3b8"))
	draw_string(font, origin + Vector2(-18, 26), "Earth", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("e2e8f0"))
	draw_string(font, target + Vector2(-58, 26), _spacecraft_id, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.35, 14, Color("e2e8f0"))
	if _distance_km > 0.0:
		draw_string(font, Vector2(14, size.y - 8), "%.3f km configured · %.3f s one way · epoch %.3f s" % [_distance_km, _one_way_s, _epoch_s], HORIZONTAL_ALIGNMENT_LEFT, size.x - 28, 12, Color("b7c6cf"))
