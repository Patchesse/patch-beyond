extends Node2D
class_name PatchessePlaceholder

## Original geometric placeholder only; it does not establish final character art.

var motion_state := "idle_south"
var _animation_elapsed := 0.0
var _frame := 0
var _facing := Vector2.DOWN
var _movement_mode := "idle"
var _jump_height := 0.0


func set_motion(direction: Vector2, movement_mode := "walk", jump_height := 0.0) -> void:
	if direction.length_squared() > 0.01:
		_facing = direction
	_movement_mode = movement_mode
	_jump_height = jump_height
	var state_mode := movement_mode
	if movement_mode == "walk" and direction.length_squared() < 0.01:
		state_mode = "idle"
	var next_motion_state := "%s_%s" % [state_mode, _facing_name()]
	if next_motion_state == motion_state:
		queue_redraw()
		return
	motion_state = next_motion_state
	_animation_elapsed = 0.0
	_frame = 0
	queue_redraw()


func _facing_name() -> String:
	if absf(_facing.x) > absf(_facing.y):
		return "east" if _facing.x > 0.0 else "west"
	return "south" if _facing.y > 0.0 else "north"


func _process(delta: float) -> void:
	_animation_elapsed += delta
	var frame_duration := 0.30
	if motion_state.begins_with("run_") or motion_state.begins_with("jump_"):
		frame_duration = 0.08
	elif motion_state.begins_with("walk_"):
		frame_duration = 0.12
	elif motion_state.begins_with("crouch_"):
		frame_duration = 0.20
	if _animation_elapsed >= frame_duration:
		_animation_elapsed = 0.0
		_frame = (_frame + 1) % 2
		queue_redraw()


func _draw() -> void:
	var outline := Color("111a2e")
	var coat := Color("46e0d0")
	var accent := Color("d78cff")
	var light := Color("f4f5ff")
	if motion_state.begins_with("run_"):
		coat = Color("ffd36e")
	elif motion_state.begins_with("crouch_"):
		coat = Color("55b9b2")
	elif motion_state.begins_with("jump_"):
		coat = Color("d78cff")

	# Shadow stays on the floor while only the placeholder art rises visually.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2(0.0, 34.0), 11.0, Color(0.02, 0.04, 0.08, 0.48))
	draw_set_transform(
		Vector2(0.0, -_jump_height),
		0.0,
		Vector2(1.0, 0.72) if motion_state.begins_with("crouch_") else Vector2.ONE
	)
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
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
