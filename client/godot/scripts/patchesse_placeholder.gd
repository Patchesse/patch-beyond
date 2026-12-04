extends Node2D
class_name PatchessePlaceholder

## Original geometric placeholder only; it does not establish final character art.

var motion_state := "idle_south"
var _animation_elapsed := 0.0
var _frame := 0

func set_motion(direction: Vector2) -> void:
	var next_motion_state: String
	if direction.length_squared() < 0.01:
		next_motion_state = "idle_south"
	else:
		if absf(direction.x) > absf(direction.y):
			next_motion_state = "walk_east" if direction.x > 0.0 else "walk_west"
		else:
			next_motion_state = "walk_south" if direction.y > 0.0 else "walk_north"
	if next_motion_state == motion_state:
		return
	motion_state = next_motion_state
	_animation_elapsed = 0.0
	_frame = 0
	queue_redraw()

func _process(delta: float) -> void:
	_animation_elapsed += delta
	var frame_duration := 0.30 if motion_state.begins_with("idle") else 0.12
	if _animation_elapsed >= frame_duration:
		_animation_elapsed = 0.0
		_frame = (_frame + 1) % 2
		queue_redraw()

func _draw() -> void:
	var outline := Color("111a2e")
	var coat := Color("46e0d0")
	var accent := Color("d78cff")
	var light := Color("f4f5ff")
	var body := PackedVector2Array([
		Vector2(-12, -8), Vector2(-12, -16), Vector2(-6, -12),
		Vector2(-1, -16), Vector2(5, -12), Vector2(12, -14),
		Vector2(12, -7), Vector2(15, -2), Vector2(13, 9),
		Vector2(8, 13), Vector2(-8, 13), Vector2(-14, 7),
		Vector2(-15, -2),
	])
	draw_colored_polygon(body, coat)
	draw_polyline(body + PackedVector2Array([body[0]]), outline, 2.0, false)
	draw_rect(Rect2(-7, -11, 3, 3), accent)
	draw_rect(Rect2(5, -11, 3, 3), accent)
	var eye_y := -4 if motion_state.ends_with("north") else -2
	draw_rect(Rect2(-7, eye_y, 3, 3), light)
	draw_rect(Rect2(4, eye_y, 3, 3), light)
	draw_rect(Rect2(-2, 4, 4, 2), outline)
	if _frame == 0:
		draw_rect(Rect2(-17, 1, 5, 2), accent)
		draw_rect(Rect2(12, -6, 5, 2), light)
	else:
		draw_rect(Rect2(-15, -5, 4, 2), light)
		draw_rect(Rect2(14, 4, 5, 2), accent)
	draw_rect(Rect2(-10, 13, 6, 3), outline)
	draw_rect(Rect2(4, 13, 6, 3), outline)
