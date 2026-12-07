extends Control
class_name GuidedActionIndicator

## A non-interactive highlight and animated pointer for the one active UI target.

var _target: Control
var _reduced_motion := false
var _phase := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_process(true)
	hide()


func set_target(target: Control, reduced_motion: bool) -> void:
	_target = target
	_reduced_motion = reduced_motion
	visible = _target_is_available()
	queue_redraw()


func target_rect() -> Rect2:
	if not _target_is_available():
		return Rect2()
	var relative := get_global_transform_with_canvas().affine_inverse() * _target.get_global_transform_with_canvas()
	return Rect2(relative.origin, relative.basis_xform(_target.size))


func _process(delta: float) -> void:
	if not _target_is_available():
		hide()
		queue_redraw()
		return
	show()
	if not _reduced_motion:
		_phase = fposmod(_phase + delta * 2.0, TAU)
	queue_redraw()


func _draw() -> void:
	if not _target_is_available():
		return
	var rect := target_rect()
	if rect.size.x < 1.0 or rect.size.y < 1.0:
		return
	var glow := Color(0.07, 0.16, 0.19, 0.3)
	var outline := Color("ffd166")
	var shadow := Color(0.015, 0.025, 0.035, 0.95)
	draw_rect(rect.grow(5.0), glow, true)
	draw_rect(rect.grow(4.0), shadow, false, 5.0, true)
	draw_rect(rect.grow(3.0), outline, false, 2.0, true)

	var direction := Vector2.DOWN
	var tip := Vector2(rect.get_center().x, rect.position.y - 9.0)
	if tip.y < 42.0:
		direction = Vector2.UP
		tip = Vector2(rect.get_center().x, rect.end.y + 9.0)
	if not _reduced_motion:
		tip -= direction * (sin(_phase) * 3.0)
	var tail := tip - direction * 24.0
	draw_line(tail, tip, shadow, 6.0, true)
	draw_line(tail, tip, outline, 3.0, true)
	var perpendicular := Vector2(-direction.y, direction.x)
	for side in [-1.0, 1.0]:
		var head_end: Vector2 = tip - direction * 8.0 + perpendicular * 6.0 * side
		draw_line(tip, head_end, shadow, 6.0, true)
		draw_line(tip, head_end, outline, 3.0, true)


func _target_is_available() -> bool:
	if not is_instance_valid(_target) or not _target.is_visible_in_tree():
		return false
	if _target is BaseButton and (_target as BaseButton).disabled:
		return false
	return true
