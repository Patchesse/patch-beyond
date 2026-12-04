extends Control

var _zoom := 1.0
var _offset := 0.0
var _selected := 1

func _ready() -> void:
	custom_minimum_size.y = 124
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE

func adjust_zoom(multiplier: float) -> void:
	_zoom = clampf(_zoom * multiplier, 0.75, 2.0)
	queue_redraw()

func pan(direction: float) -> void:
	_offset = clampf(_offset + direction * 24, -72, 72)
	queue_redraw()

func select_target(index: int) -> void:
	_selected = index
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("101b26"))
	var y := size.y * 0.57
	var center := size.x / 2.0 + _offset
	var half_span := size.x * 0.22 * _zoom
	var origin := Vector2(center - half_span, y)
	var target := Vector2(center + half_span, y)
	draw_line(Vector2(16, y), Vector2(size.x - 16, y), Color("4f6e87"), 1)
	draw_dashed_line(origin, target, Color("62dceb"), 2.0, 7.0)
	draw_circle(origin, 8.0, Color("62dceb"))
	draw_circle(target, 8.0, Color("eac16c"))
	draw_arc(origin if _selected == 0 else target, 13, 0, TAU, 24, Color.WHITE, 1.0)
	var font := get_theme_default_font()
	draw_string(font, origin + Vector2(-18, 26), "Earth", HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	draw_string(font, target + Vector2(-37, 26), "Training target", HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	draw_string(font, Vector2(14, 23), "Educational schematic · relative separation · not to scale",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("94b3c4"))
