extends Control
class_name SpacecraftVisualization

var spacecraft_id := "SIM-SPACECRAFT-001"
var spacecraft_name := "Fictional training probe"
var phase := "idle"
var phase_label := "Awaiting a virtual command"
var operational_status := "Unknown"
var _earth_label: Label
var _spacecraft_label: Label
var _phase_label: Label


func _ready() -> void:
	if custom_minimum_size.y <= 0.0:
		custom_minimum_size = Vector2(custom_minimum_size.x, 100.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_earth_label = _make_label("Earth")
	_spacecraft_label = _make_label("Probe-001")
	_spacecraft_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_phase_label = _make_label(phase_label)
	_phase_label.add_theme_font_size_override("font_size", 12)
	_layout_labels()
	queue_redraw()


func _make_label(value: String) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = value
	label.add_theme_font_size_override("font_size", 12)
	add_child(label)
	return label


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_instance_valid(_phase_label):
		_layout_labels()


func _layout_labels() -> void:
	if not is_instance_valid(_earth_label):
		return
	var earth_x := size.x * 0.16
	var craft_x := size.x * 0.79
	var label_y := size.y - 37.0
	_earth_label.position = Vector2(maxf(4.0, earth_x - 24.0), label_y)
	_earth_label.size = Vector2(clampf(size.x * 0.22, 54.0, 78.0), 16.0)
	var craft_width := clampf(size.x * 0.46, 88.0, 180.0)
	_spacecraft_label.position = Vector2(minf(size.x - craft_width - 4.0, craft_x - craft_width * 0.5), label_y)
	_spacecraft_label.size = Vector2(craft_width, 16.0)
	_phase_label.position = Vector2(10.0, size.y - 18.0)
	_phase_label.size = Vector2(maxf(0.0, size.x - 20.0), 16.0)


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
	if is_instance_valid(_phase_label):
		_phase_label.text = phase_label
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("141f22"), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color("55636b"), false, 1.0)
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	draw_string(font, Vector2(10.0, font_size + 2.0), "Fictional training probe · schematic not to scale", HORIZONTAL_ALIGNMENT_LEFT, size.x - 20.0, font_size - 2, Color("94a3b8"))
	var diagram_top := 20.0
	var diagram_bottom := size.y - 36.0
	var center_y := (diagram_top + diagram_bottom) * 0.5
	var radius := minf(16.0, maxf(8.0, (diagram_bottom - diagram_top) * 0.5))
	var earth := Vector2(size.x * 0.16, center_y)
	var craft := Vector2(size.x * 0.79, center_y)
	draw_dashed_line(earth, craft, Color("55636b"), 1.0, 7.0)
	draw_circle(earth, radius, Color("1d6679"))
	draw_arc(earth, radius, PI * 0.08, PI * 0.91, 18, Color("62dceb"), 2.0)
	draw_arc(earth, radius, PI * 1.08, PI * 1.92, 18, Color("285566"), 2.0)
	_draw_probe(craft, radius)
	var signal_color := Color("62dceb")
	match phase:
		"in_transit":
			draw_line(earth + Vector2(radius + 3.0, 0.0), craft - Vector2(radius + 4.0, 0.0), signal_color, 3.0)
			_draw_arrow(craft - Vector2(radius + 7.0, 0.0), signal_color, 1)
		"processing":
			draw_arc(craft, radius + 6.0, 0.0, TAU, 24, Color("eac16c"), 3.0)
		"response_in_transit":
			signal_color = Color("c3a6ed")
			draw_line(craft - Vector2(radius + 4.0, 0.0), earth + Vector2(radius + 3.0, 0.0), signal_color, 3.0)
			_draw_arrow(earth + Vector2(radius + 8.0, 0.0), signal_color, -1)
		"completed":
			draw_arc(earth, radius + 5.0, 0.0, TAU, 24, Color("a1e870"), 2.0)
		"rejected":
			signal_color = Color("e57878")
			draw_line(earth + Vector2(radius + 3.0, 0.0), craft - Vector2(radius + 4.0, 0.0), signal_color, 2.0)
	if is_instance_valid(_phase_label):
		var state_color := Color("94a3b8")
		if phase in ["in_transit", "processing", "response_in_transit"]:
			state_color = Color("eac16c")
		elif phase == "completed":
			state_color = Color("a1e870")
		elif phase == "rejected":
			state_color = Color("e57878")
		_phase_label.add_theme_color_override("font_color", state_color)
	_layout_labels()
	var visible_id := spacecraft_id
	if visible_id.begins_with("SIM-SPACECRAFT-"):
		visible_id = "Probe-" + visible_id.trim_prefix("SIM-SPACECRAFT-")
	if is_instance_valid(_spacecraft_label):
		_spacecraft_label.text = visible_id
		_spacecraft_label.add_theme_color_override("font_color", Color("e2e8f0"))
	if is_instance_valid(_earth_label):
		_earth_label.add_theme_color_override("font_color", Color("e2e8f0"))


func _draw_probe(center: Vector2, radius: float) -> void:
	var body := PackedVector2Array([
		center + Vector2(-radius * 0.72, -radius * 0.30),
		center + Vector2(radius * 0.18, -radius * 0.30),
		center + Vector2(radius * 0.62, 0.0),
		center + Vector2(radius * 0.18, radius * 0.30),
		center + Vector2(-radius * 0.72, radius * 0.30),
	])
	draw_colored_polygon(body, Color("e2e8f0"))
	var panel_y := radius * 0.62
	draw_rect(Rect2(center + Vector2(-radius * 1.45, -panel_y), Vector2(radius * 0.55, panel_y * 2.0)), Color("62dceb"))
	draw_rect(Rect2(center + Vector2(radius * 0.85, -panel_y), Vector2(radius * 0.55, panel_y * 2.0)), Color("62dceb"))
	for segment in range(1, 3):
		var x := center.x - radius * 1.45 + float(segment) * radius * 0.18
		draw_line(Vector2(x, center.y - panel_y), Vector2(x, center.y + panel_y), Color("285566"), 1.0)
	var dish_center := center + Vector2(-radius * 0.62, -radius * 0.9)
	draw_arc(dish_center, radius * 0.55, PI * 1.15, PI * 1.85, 16, Color("eac16c"), 2.0)
	draw_line(dish_center + Vector2(0.0, radius * 0.4), center + Vector2(-radius * 0.2, -radius * 0.15), Color("eac16c"), 1.5)
	draw_circle(center + Vector2(radius * 0.1, 0.0), 2.5, Color("1d6679"))


func _draw_arrow(tip: Vector2, color: Color, direction: int) -> void:
	var sign := float(direction)
	draw_line(tip, tip + Vector2(-sign * 8.0, -6.0), color, 3.0)
	draw_line(tip, tip + Vector2(-sign * 8.0, 6.0), color, 3.0)
