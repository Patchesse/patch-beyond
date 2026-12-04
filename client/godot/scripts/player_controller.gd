extends CharacterBody2D
class_name PatchessePlayer

signal interaction_requested(station: Node)
signal nearby_station_changed(station: Node2D)

@export var move_speed := 145.0

@onready var interaction_area: Area2D = $InteractionArea
@onready var placeholder: PatchessePlaceholder = $PatchessePlaceholder

var _nearest_station: Node2D
var _controls_enabled := true

func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	if not enabled:
		velocity = Vector2.ZERO
		placeholder.set_motion(Vector2.ZERO)

func _physics_process(_delta: float) -> void:
	if not _controls_enabled:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var input_direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_direction.length_squared() > 1.0:
		input_direction = input_direction.normalized()
	velocity = input_direction * move_speed
	move_and_slide()
	_update_nearest_station()
	placeholder.set_motion(input_direction)

func _unhandled_input(event: InputEvent) -> void:
	if _controls_enabled and event.is_action_pressed("interact") and _nearest_station != null:
		interaction_requested.emit(_nearest_station)
		get_viewport().set_input_as_handled()

func _update_nearest_station() -> void:
	var previous := _nearest_station
	var closest: Node2D
	var closest_distance := INF
	for body in interaction_area.get_overlapping_bodies():
		if not body.is_in_group("interactable") or not body is Node2D:
			continue
		var station := body as Node2D
		var distance := global_position.distance_squared_to(station.global_position)
		if distance < closest_distance:
			closest = station
			closest_distance = distance
	_nearest_station = closest
	if previous != closest:
		nearby_station_changed.emit(closest)
