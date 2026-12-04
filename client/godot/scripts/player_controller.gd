extends CharacterBody2D
class_name PatchessePlayer

signal interaction_requested(station: Node)
signal nearby_station_changed(station: Node2D)
signal action_performed(action: String)

@export_group("Movement")
@export var walk_speed := 145.0
@export var sprint_speed := 235.0
@export var crouch_speed := 78.0
@export var jump_duration := 0.36
@export var jump_visual_height := 18.0
@export var acceleration := 2900.0
@export var deceleration := 3400.0

@onready var interaction_area: Area2D = $InteractionArea
@onready var placeholder: PatchessePlaceholder = $PatchessePlaceholder
@onready var _input_manager: PatchBeyondInputManager = get_node("/root/InputManager") as PatchBeyondInputManager

var _nearest_station: Node2D
var _controls_enabled := true
var _jump_remaining := 0.0
var _jump_button_down := false
var _interaction_remaining := 0.0
var _was_sprinting := false
var _was_crouching := false


func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	if enabled:
		_interaction_remaining = 0.0
	else:
		velocity = Vector2.ZERO
		_jump_remaining = 0.0
		_jump_button_down = false
		if _interaction_remaining <= 0.0:
			placeholder.set_motion(Vector2.ZERO, "idle")


func play_interaction() -> void:
	_interaction_remaining = 0.56
	placeholder.set_motion(Vector2.ZERO, "interact")


func is_station_in_range(station: Node) -> bool:
	return _nearest_station == station and _has_clear_interaction_path(station)


func get_nearest_station() -> Node2D:
	return _nearest_station


func _physics_process(delta: float) -> void:
	_interaction_remaining = maxf(0.0, _interaction_remaining - delta)
	var interacting := _interaction_remaining > 0.0
	var direction := (
		_input_manager.get_movement_vector()
		if _controls_enabled and not interacting
		else Vector2.ZERO
	)
	var crouching := _controls_enabled and _input_manager.action_pressed("crouch")
	var sprinting := (
		_controls_enabled
		and not crouching
		and _input_manager.action_pressed("sprint")
	)
	var jump_button_down := _controls_enabled and _input_manager.action_pressed("jump")
	if jump_button_down and not _jump_button_down and not crouching:
		_jump_remaining = jump_duration
		if _controls_enabled:
			action_performed.emit("jump")
	_jump_button_down = jump_button_down
	if _jump_remaining > 0.0:
		_jump_remaining = maxf(0.0, _jump_remaining - delta)

	var selected_speed := walk_speed
	var movement_mode := "walk"
	if crouching:
		selected_speed = crouch_speed
		movement_mode = "crouch"
	elif sprinting:
		selected_speed = sprint_speed
		movement_mode = "run"
	if _jump_remaining > 0.0:
		movement_mode = "jump"
	if interacting:
		movement_mode = "interact"
	if not _controls_enabled or interacting or _input_manager.is_text_entry_focused():
		velocity = Vector2.ZERO
	else:
		var rate := acceleration if direction != Vector2.ZERO else deceleration
		velocity = velocity.move_toward(direction * selected_speed, rate * delta)
	move_and_slide()
	if _controls_enabled and crouching and not _was_crouching:
		action_performed.emit("crouch")
	if _controls_enabled and sprinting and direction != Vector2.ZERO and not _was_sprinting:
		action_performed.emit("sprint")
	_was_crouching = _controls_enabled and crouching
	_was_sprinting = _controls_enabled and sprinting and direction != Vector2.ZERO
	_update_nearest_station()
	var jump_progress := 1.0 - (_jump_remaining / jump_duration)
	var jump_height := sin(jump_progress * PI) * jump_visual_height if _jump_remaining > 0.0 else 0.0
	placeholder.set_motion(direction, movement_mode, jump_height)


func _unhandled_input(event: InputEvent) -> void:
	if (
		_controls_enabled
		and _nearest_station != null
		and _input_manager.event_is_action_pressed(event, "interact")
	):
		play_interaction()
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
		if not _has_clear_interaction_path(station):
			continue
		var distance := global_position.distance_squared_to(station.global_position)
		if distance < closest_distance:
			closest = station
			closest_distance = distance
	_nearest_station = closest
	if previous != closest:
		nearby_station_changed.emit(closest)


func _has_clear_interaction_path(station: Node) -> bool:
	if not station is CollisionObject2D:
		return false
	var interaction_target := (station as Node2D).global_position
	if station.has_method("interaction_target"):
		var configured_target: Variant = station.call("interaction_target")
		if configured_target is Vector2:
			interaction_target = configured_target
	var query := PhysicsRayQueryParameters2D.create(
		global_position,
		interaction_target,
		1,
		[get_rid(), (station as CollisionObject2D).get_rid()]
	)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()
