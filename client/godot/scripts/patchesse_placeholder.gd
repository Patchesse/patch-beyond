extends Node2D
class_name PatchessePlaceholder

## Provisional original sprite art. It does not establish final approved character art.

const SPRITE_SHEET: Texture2D = preload("res://assets/characters/patchesse_sprite_sheet.png")
const FRAME_SIZE := Vector2(256.0, 256.0)
const FRAME_COUNT := 4
const ACTION_ROWS := {
	"idle": 0,
	"walk": 1,
	"run": 2,
	"crouch": 3,
	"jump": 4,
	"interact": 5,
}

var motion_state := "idle_south"
var _animation_elapsed := 0.0
var _frame := 0
var _facing := Vector2.DOWN
var _jump_height := 0.0
var _sprite: Sprite2D


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.name = "PatchesseSprite"
	_sprite.texture = SPRITE_SHEET
	_sprite.region_enabled = true
	_sprite.region_rect = Rect2(Vector2.ZERO, FRAME_SIZE)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(0.22, 0.22)
	_sprite.offset = Vector2(0.0, -2.0)
	add_child(_sprite)
	_update_sprite()


func set_motion(direction: Vector2, movement_mode := "walk", jump_height := 0.0) -> void:
	if direction.length_squared() > 0.01:
		_facing = direction.normalized()
	_jump_height = jump_height
	var state_mode := movement_mode
	if direction.length_squared() < 0.01 and movement_mode in ["walk", "run"]:
		state_mode = "idle"
	var next_motion_state := "%s_%s" % [state_mode, _facing_name()]
	if next_motion_state != motion_state:
		motion_state = next_motion_state
		_animation_elapsed = 0.0
		_frame = 0
	_update_sprite()


func _facing_name() -> String:
	if absf(_facing.x) > absf(_facing.y):
		return "east" if _facing.x > 0.0 else "west"
	return "south" if _facing.y > 0.0 else "north"


func _process(delta: float) -> void:
	_animation_elapsed += delta
	var frame_duration := 0.34
	if motion_state.begins_with("run_") or motion_state.begins_with("jump_"):
		frame_duration = 0.09
	elif motion_state.begins_with("walk_"):
		frame_duration = 0.13
	elif motion_state.begins_with("crouch_"):
		frame_duration = 0.20
	elif motion_state.begins_with("interact_"):
		frame_duration = 0.14
	if _animation_elapsed >= frame_duration:
		_animation_elapsed = 0.0
		_frame = (_frame + 1) % FRAME_COUNT
		_update_sprite()


func _update_sprite() -> void:
	if not is_instance_valid(_sprite):
		return
	var action := motion_state.get_slice("_", 0)
	var row := int(ACTION_ROWS.get(action, 0))
	_sprite.region_rect = Rect2(Vector2(_frame * FRAME_SIZE.x, row * FRAME_SIZE.y), FRAME_SIZE)
	_sprite.rotation = Vector2.DOWN.angle_to(_facing)
	_sprite.position = Vector2(0.0, -_jump_height - 2.0)
