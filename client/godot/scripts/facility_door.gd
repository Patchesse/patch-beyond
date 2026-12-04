extends StaticBody2D

signal state_changed

enum State { CLOSED, OPENING, OPEN, CLOSING, LOCKED }
const WIDTH := 56.0
const HEIGHT := 18.0
const DURATION := 0.32

var state := State.CLOSED
var openness := 0.0
var _shape := RectangleShape2D.new()
var _threshold := RectangleShape2D.new()

func _ready() -> void:
	collision_layer = 3
	collision_mask = 0
	add_to_group("interactable")
	_shape.size = Vector2(WIDTH, HEIGHT)
	_threshold.size = Vector2(WIDTH - 4.0, HEIGHT + 12.0)
	var collision := CollisionShape2D.new()
	collision.shape = _shape
	add_child(collision)

func set_locked(locked: bool) -> void:
	if state == State.CLOSED and locked:
		_change(State.LOCKED)
	elif state == State.LOCKED and not locked:
		_change(State.CLOSED)

func prompt() -> String:
	match state:
		State.CLOSED: return "Open door"
		State.OPEN: return "Close door"
		State.LOCKED: return "Access restricted — Complete current objective"
		State.OPENING: return "Door opening"
		State.CLOSING: return "Door closing"
	return ""

func interact() -> void:
	if state == State.CLOSED:
		_change(State.OPENING)
	elif state == State.OPEN and not _occupied():
		_change(State.CLOSING)

func _physics_process(delta: float) -> void:
	if state == State.OPENING:
		openness = move_toward(openness, 1.0, delta / DURATION)
		if openness >= 1.0:
			collision_layer = 2
			_change(State.OPEN)
	elif state == State.CLOSING:
		if _occupied():
			_change(State.OPENING)
		else:
			openness = move_toward(openness, 0.0, delta / DURATION)
			if openness <= 0.0:
				collision_layer = 3
				_change(State.CLOSED)
	else:
		return
	queue_redraw()

func _occupied() -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _threshold
	query.transform = global_transform
	query.collision_mask = 1
	query.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()

func _change(next: State) -> void:
	state = next
	state_changed.emit()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-WIDTH / 2, -14, WIDTH, 28), Color("243746"))
	var leaf := (WIDTH / 2 - 2.0) * (1.0 - openness)
	if leaf > 0.0:
		draw_rect(Rect2(-WIDTH / 2 + 2.0, -9, leaf, HEIGHT), Color("8ca8bf"))
		draw_rect(Rect2(WIDTH / 2 - 2.0 - leaf, -9, leaf, HEIGHT), Color("8ca8bf"))
	if state in [State.OPEN, State.CLOSING, State.OPENING]:
		draw_rect(Rect2(-WIDTH / 2 + leaf + 2, -9, WIDTH - 4 - 2 * leaf, HEIGHT), Color("526779"))
	draw_rect(Rect2(-8, -15, 16, 3), Color("eac16c") if state == State.LOCKED else Color("a1e870"))
