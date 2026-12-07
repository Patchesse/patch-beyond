extends PanelContainer

const SCHEMATIC = preload("res://scripts/tracking_schematic.gd")
const SPACECRAFT = preload("res://scripts/spacecraft_visualization.gd")

signal closed
signal action_selected(action: String)

var _title: Label
var _connection: Label
var _guidance_label: Label
var _guidance_card: PanelContainer
var _body: Label
var _details: Label
var _details_toggle: Button
var _actions: HBoxContainer
var _schematic: TrackingSchematic
var _spacecraft: SpacecraftVisualization
var _navigation: HBoxContainer
var _visual_heading: Label
var _operation_heading: Label
var _status := "Not connected"
var _summary := ""
var _detail_text := ""
var _station_kind := "general"
var _is_connected := false


func _ready() -> void:
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 23)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_connection = Label.new()
	_connection.add_theme_font_size_override("font_size", 13)
	header.add_child(_connection)
	_guidance_card = PanelContainer.new()
	_guidance_card.name = "GuidedActionStrip"
	column.add_child(_guidance_card)
	var guidance_margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		guidance_margin.add_theme_constant_override("margin_" + side, 8)
	_guidance_card.add_child(guidance_margin)
	_guidance_label = Label.new()
	_guidance_label.name = "GuidedActionText"
	_guidance_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guidance_label.add_theme_color_override("font_color", Color("d3eaf1"))
	guidance_margin.add_child(_guidance_label)
	var monitors := HBoxContainer.new()
	monitors.add_theme_constant_override("separation", 16)
	monitors.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(monitors)
	var visual_panel := _make_monitor(monitors, "Training spacecraft")
	_visual_heading = visual_panel.get_node("MonitorHeading") as Label
	var visual_stack := VBoxContainer.new()
	visual_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	visual_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	visual_panel.add_child(visual_stack)
	_spacecraft = SPACECRAFT.new()
	_spacecraft.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	visual_stack.add_child(_spacecraft)
	_schematic = SCHEMATIC.new()
	_schematic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	visual_stack.add_child(_schematic)
	_navigation = HBoxContainer.new()
	visual_stack.add_child(_navigation)
	_plot_button("Zoom +", _schematic.adjust_zoom.bind(1.25))
	_plot_button("Zoom −", _schematic.adjust_zoom.bind(0.8))
	_plot_button("Pan", _schematic.pan.bind(1.0))
	_plot_button("Reset view", _schematic.reset_view)
	var reference := OptionButton.new()
	reference.name = "SchematicReference"
	reference.add_item("Earth reference")
	reference.add_item("Training probe")
	reference.select(1)
	reference.item_selected.connect(_schematic.select_target)
	_navigation.add_child(reference)
	var operation_panel := _make_monitor(monitors, "Current operation")
	_operation_heading = operation_panel.get_node("MonitorHeading") as Label
	var operation_column := VBoxContainer.new()
	operation_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	operation_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	operation_panel.add_child(operation_column)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	operation_column.add_child(scroll)
	var summary_column := VBoxContainer.new()
	summary_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_column.add_theme_constant_override("separation", 8)
	scroll.add_child(summary_column)
	_body = Label.new()
	_body.name = "StationSummary"
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_font_size_override("font_size", 16)
	summary_column.add_child(_body)
	_details_toggle = Button.new()
	_details_toggle.text = "Show details"
	_details_toggle.custom_minimum_size.y = 34
	_details_toggle.pressed.connect(_toggle_details)
	summary_column.add_child(_details_toggle)
	_details = Label.new()
	_details.name = "StationDetails"
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.visible = false
	summary_column.add_child(_details)
	_actions = HBoxContainer.new()
	_actions.name = "StationActions"
	_actions.add_theme_constant_override("separation", 8)
	column.add_child(_actions)
	var close_button := Button.new()
	close_button.text = "Back to Game"
	close_button.custom_minimum_size.y = 40
	close_button.pressed.connect(func() -> void: closed.emit())
	column.add_child(close_button)
	_schematic.hide()


func _make_monitor(parent: Control, heading_text: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var heading := Label.new()
	heading.name = "MonitorHeading"
	heading.text = heading_text
	heading.add_theme_color_override("font_color", Color("62dceb"))
	column.add_child(heading)
	return column


func _plot_button(caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 34
	button.pressed.connect(callback)
	_navigation.add_child(button)


func present(title: String, body: String, action := "", caption := "") -> void:
	present_station(title, body, "", "general", {}, {}, false, action, caption)


func present_station(
	title: String,
	body: String,
	details: String,
	kind: String,
	state: Dictionary,
	link: Dictionary,
	connected: bool,
	action := "",
	caption := ""
) -> void:
	_title.text = title
	_summary = body
	_detail_text = details
	_station_kind = kind
	_is_connected = connected
	_visual_heading.text = "Navigation schematic" if kind == "navigation" else "Spacecraft visualization"
	_body.text = _summary
	_details.text = _detail_text
	_details.visible = false
	_details_toggle.visible = not details.is_empty()
	_details_toggle.text = "Show details"
	_connection.text = "Connected" if connected else "Offline"
	_connection.add_theme_color_override("font_color", Color("a1e870") if connected else Color("eac16c"))
	_schematic.visible = kind == "navigation"
	_spacecraft.visible = kind != "navigation"
	_navigation.visible = kind == "navigation"
	_spacecraft.update_from_state(state, link)
	if kind == "navigation":
		_schematic.set_mission_data(str(link.get("target", "Fictional training probe")), link, state)
	for child in _actions.get_children():
		_actions.remove_child(child)
		child.queue_free()
	if not action.is_empty():
		var button := Button.new()
		button.name = "StationActionButton"
		button.text = caption
		button.custom_minimum_size.y = 40
		button.pressed.connect(func() -> void: action_selected.emit(action))
		_actions.add_child(button)
	show()


func update_body(body: String) -> void:
	if _summary != body:
		_summary = body
		_body.text = body


func update_guidance(text: String) -> void:
	if not is_instance_valid(_guidance_label):
		return
	var clean_text := text.strip_edges()
	_guidance_card.visible = not clean_text.is_empty()
	_guidance_label.text = "CURRENT ACTION  ·  %s" % clean_text if not clean_text.is_empty() else ""


func update_details(details: String) -> void:
	if _detail_text != details:
		_detail_text = details
		_details.text = details
		_details_toggle.visible = not details.is_empty()


func update_state(state: Dictionary, link: Dictionary, connected: bool) -> void:
	_is_connected = connected
	_connection.text = "Connected" if connected else "Offline"
	_connection.add_theme_color_override("font_color", Color("a1e870") if connected else Color("eac16c"))
	_spacecraft.update_from_state(state, link)
	if _station_kind == "navigation":
		_schematic.set_mission_data(str(link.get("target", "Training spacecraft")), link, state)


func _toggle_details() -> void:
	_details.visible = not _details.visible
	_details_toggle.text = "Hide details" if _details.visible else "Show details"
