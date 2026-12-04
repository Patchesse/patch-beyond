extends Control
class_name MissionControlHud

signal connect_requested
signal pause_requested
signal resume_requested
signal step_requested
signal speed_requested(factor: float)

var _api_label: Label
var _mission_label: Label
var _time_label: Label
var _status_label: Label
var _scale_label: Label
var _pending_label: Label
var _next_event_label: Label
var _hint_label: Label

func _ready() -> void:
	_build_interface()

func set_connection_status(status: String) -> void:
	if not is_instance_valid(_api_label):
		return
	if status == "connected":
		_api_label.text = tr("UI_API_CONNECTED")
	else:
		_api_label.text = tr("UI_API_DISCONNECTED")

func update_state(state: Dictionary) -> void:
	if not is_instance_valid(_time_label):
		return
	var simulation: Dictionary = state.get("simulation", {})
	var spacecraft: Dictionary = state.get("spacecraft", {})
	_time_label.text = "%s: %.3f s" % [
		tr("UI_TIME"), float(simulation.get("current_time_s", 0.0))
	]
	_status_label.text = "%s: %s" % [
		tr("UI_STATUS"), str(simulation.get("status", "unknown"))
	]
	_scale_label.text = "%s: ×%s" % [
		tr("UI_SCALE"), str(simulation.get("time_scale", 1.0))
	]
	_pending_label.text = "%s: %s" % [
		tr("UI_PENDING"), str(simulation.get("pending_event_count", 0))
	]
	var next_event: Variant = simulation.get("next_scheduled_event")
	if next_event is Dictionary:
		_next_event_label.text = "%s: %s @ %.3f s" % [
			tr("UI_NEXT_EVENT"),
			str(next_event.get("event_type", "event")),
			float(next_event.get("scheduled_time_s", 0.0)),
		]
	else:
		_next_event_label.text = "%s: —" % tr("UI_NEXT_EVENT")
	_mission_label.text = "%s: %s  •  %s" % [
		tr("UI_MISSION_STATUS"),
		str(spacecraft.get("operational_status", "unknown")),
		tr("UI_SIMULATED_ONLY"),
	]

func set_interaction_hint(station_title: String = "") -> void:
	if not is_instance_valid(_hint_label):
		return
	if station_title.is_empty():
		_hint_label.text = tr("UI_INTERACTION_HINT")
	else:
		_hint_label.text = "%s — E" % station_title

func show_message(message: String) -> void:
	if is_instance_valid(_api_label):
		_api_label.text = message

func _build_interface() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var top_panel := PanelContainer.new()
	top_panel.anchor_left = 0.0
	top_panel.anchor_right = 1.0
	top_panel.anchor_top = 0.0
	top_panel.anchor_bottom = 0.0
	top_panel.offset_bottom = 116.0
	add_child(top_panel)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 5)
	top_panel.add_child(column)
	var title_row := HBoxContainer.new()
	column.add_child(title_row)
	var title := Label.new()
	title.text = tr("UI_TITLE")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	_api_label = Label.new()
	_api_label.text = tr("UI_API_DISCONNECTED")
	title_row.add_child(_api_label)
	var state_row := HBoxContainer.new()
	column.add_child(state_row)
	_mission_label = _add_label(state_row, tr("UI_MISSION_STATUS"))
	_time_label = _add_label(state_row, "%s: —" % tr("UI_TIME"))
	_status_label = _add_label(state_row, "%s: —" % tr("UI_STATUS"))
	_scale_label = _add_label(state_row, "%s: ×1" % tr("UI_SCALE"))
	_pending_label = _add_label(state_row, "%s: 0" % tr("UI_PENDING"))
	var control_row := HBoxContainer.new()
	column.add_child(control_row)
	var connect_button := Button.new()
	connect_button.text = tr("UI_CONNECT")
	connect_button.pressed.connect(func() -> void: connect_requested.emit())
	control_row.add_child(connect_button)
	var pause_button := Button.new()
	pause_button.text = tr("UI_PAUSE")
	pause_button.pressed.connect(func() -> void: pause_requested.emit())
	control_row.add_child(pause_button)
	var resume_button := Button.new()
	resume_button.text = tr("UI_RESUME")
	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	control_row.add_child(resume_button)
	var speed_selector := OptionButton.new()
	for factor in [1.0, 10.0, 100.0, 1000.0]:
		speed_selector.add_item("×%s" % str(int(factor)))
		speed_selector.set_item_metadata(speed_selector.item_count - 1, factor)
	speed_selector.item_selected.connect(_on_speed_selected.bind(speed_selector))
	control_row.add_child(speed_selector)
	var step_button := Button.new()
	step_button.text = tr("UI_STEP")
	step_button.pressed.connect(func() -> void: step_requested.emit())
	control_row.add_child(step_button)
	_next_event_label = _add_label(control_row, "%s: —" % tr("UI_NEXT_EVENT"))
	_hint_label = Label.new()
	_hint_label.text = tr("UI_INTERACTION_HINT")
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_bottom = 1.0
	_hint_label.offset_left = 16.0
	_hint_label.offset_top = -34.0
	_hint_label.offset_right = 500.0
	_hint_label.offset_bottom = -10.0
	add_child(_hint_label)

func _add_label(parent: Node, text_value: String) -> Label:
	var label := Label.new()
	label.text = text_value
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _on_speed_selected(index: int, selector: OptionButton) -> void:
	var factor: Variant = selector.get_item_metadata(index)
	if factor is float or factor is int:
		speed_requested.emit(float(factor))
