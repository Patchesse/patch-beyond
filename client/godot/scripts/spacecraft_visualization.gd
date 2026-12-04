extends Control
class_name SpacecraftVisualization

var spacecraft_id := "SIM-SPACECRAFT-001"
var spacecraft_name := "Fictional training probe"
var phase := "idle"
var phase_label := "Awaiting a virtual command"
var operational_status := "Unknown"


func _ready() -> void:
	if custom_minimum_size.y <= 0.0:
		custom_minimum_size = Vector2(custom_minimum_size.x, 132.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func update_from_state(state: Dictionary, link: Dictionary) -> void:
	spacecraft_id = str(link.get("target", spacecraft_id))
	operational_status = str(state.get("spacecraft", {}).get("operational_status", "Unknown"))
	phase = "idle"
	phase_label = "Status · %s · Idle" % operational_status
	var commands: Array = state.get("commands", [])
	if not commands.is_empty() and commands.back() is Dictionary:
		var command: Dictionary = commands.back()
		phase = str(command.get("status", "idle"))
		phase_label = "%s · %s" % [operational_status, _phase_description(phase)]
	queue_redraw()


func _phase_description(value: String) -> String:
	return {
		"in_transit": "Outbound signal",
		"processing": "Spacecraft processing",
		"response_in_transit": "Return signal",
		"completed": "Response received",
		"rejected": "Request rejected",
	}.get(value, "Idle")


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var panel := Rect2(Vector2.ZERO, size)
	draw_rect(panel, Color("141f22"), true)
	draw_rect(panel, Color("55636b"), false, 1.0)
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	draw_string(font, Vector2(10, font_size + 2), "%s · not to scale" % spacecraft_name, HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, font_size - 2, Color("94a3b8"))
	var earth := Vector2(size.x * 0.16, size.y * 0.48)
	var craft := Vector2(size.x * 0.79, size.y * 0.48)
	draw_dashed_line(earth, craft, Color("55636b"), 1.0, 7.0)
	draw_circle(earth, 18.0, Color("1d6679"))
	draw_arc(earth, 18.0, PI * 0.08, PI * 0.91, 18, Color("62dceb"), 2.0)
	draw_arc(earth, 18.0, PI * 1.08, PI * 1.92, 18, Color("285566"), 2.0)
	_draw_probe(craft)
	var visible_id := spacecraft_id
	if visible_id.begins_with("SIM-SPACECRAFT-"):
		visible_id = "Probe-" + visible_id.trim_prefix("SIM-SPACECRAFT-")
	var signal_color := Color("62dceb")
	match phase:
		"in_transit":
			draw_line(earth + Vector2(22, 0), craft - Vector2(24, 0), signal_color, 3.0)
			_draw_arrow(craft - Vector2(28, 0), signal_color, 1)
		"processing":
			draw_arc(craft, 24.0, 0.0, TAU, 24, Color("eac16c"), 3.0)
		"response_in_transit":
			signal_color = Color("c3a6ed")
			draw_line(craft - Vector2(24, 0), earth + Vector2(22, 0), signal_color, 3.0)
			_draw_arrow(earth + Vector2(27, 0), signal_color, -1)
		"completed":
			draw_arc(earth, 23.0, 0.0, TAU, 24, Color("a1e870"), 2.0)
		"rejected":
			signal_color = Color("e57878")
			draw_line(earth + Vector2(22, 0), craft - Vector2(24, 0), signal_color, 2.0)
	draw_string(font, earth + Vector2(-18, 34), "Earth", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size - 2, Color("e2e8f0"))
	draw_string(font, craft + Vector2(-54, 34), visible_id, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.39, font_size - 2, Color("e2e8f0"))
	var state_color := Color("94a3b8")
	if phase in ["in_transit", "processing", "response_in_transit"]:
		state_color = Color("eac16c")
	elif phase == "completed":
		state_color = Color("a1e870")
	elif phase == "rejected":
		state_color = Color("e57878")
	draw_string(font, Vector2(10, size.y - 8), phase_label, HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, font_size - 2, state_color)


func _draw_probe(center: Vector2) -> void:
	var body := PackedVector2Array([
		center + Vector2(-12, -5),
		center + Vector2(4, -5),
		center + Vector2(12, 0),
		center + Vector2(4, 5),
		center + Vector2(-12, 5),
	])
	draw_colored_polygon(body, Color("e2e8f0"))
	draw_rect(Rect2(center + Vector2(-24, -12), Vector2(9, 24)), Color("62dceb"))
	draw_rect(Rect2(center + Vector2(15, -12), Vector2(9, 24)), Color("62dceb"))
	draw_line(center + Vector2(-12, 0), center + Vector2(-22, -18), Color("eac16c"), 2.0)
	draw_circle(center + Vector2(-23, -20), 3.0, Color("eac16c"))


func _draw_arrow(tip: Vector2, color: Color, direction: int) -> void:
	var sign := float(direction)
	draw_line(tip, tip + Vector2(-sign * 8, -6), color, 3.0)
	draw_line(tip, tip + Vector2(-sign * 8, 6), color, 3.0)
