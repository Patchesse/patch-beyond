extends Node2D

const FACILITY_BACKGROUND: Texture2D = preload(
	"res://assets/environment/phase_b_facility_background.png"
)
const WORLD_SIZE := Vector2(1280.0, 720.0)


func _ready() -> void:
	var background := Sprite2D.new()
	background.name = "FacilityBackground"
	background.texture = FACILITY_BACKGROUND
	background.centered = false
	background.position = Vector2.ZERO
	background.scale = WORLD_SIZE / Vector2(FACILITY_BACKGROUND.get_size())
	background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	background.z_index = -100
	add_child(background)
	_add_depth_region(Rect2(211, 186, 487, 110), 285.0)
	_add_depth_region(Rect2(600, 565, 298, 40), 600.0)


func _add_depth_region(region: Rect2, foot_y: float) -> void:
	var foreground := Sprite2D.new()
	var pixel_scale := WORLD_SIZE / Vector2(FACILITY_BACKGROUND.get_size())
	foreground.texture = FACILITY_BACKGROUND
	foreground.centered = false
	foreground.region_enabled = true
	foreground.region_rect = Rect2(region.position / pixel_scale, region.size / pixel_scale)
	foreground.region_filter_clip_enabled = true
	foreground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	foreground.scale = pixel_scale
	foreground.position = Vector2(region.position.x, foot_y)
	foreground.offset.y = (region.position.y - foot_y) / pixel_scale.y
	get_parent().add_child.call_deferred(foreground)
