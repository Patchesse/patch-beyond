extends Control
class_name SimulatedTelemetryDashboard

signal close_requested
signal telemetry_request_requested
signal interpretation_selected(value: String)

@onready var _warning: Label = $Panel/Margin/Column/Warning
@onready var _status: Label = $Panel/Margin/Column/Status
@onready var _measurements: VBoxContainer = $Panel/Margin/Column/Scroll/Measurements
@onready var _request_button: Button = $Panel/Margin/Column/RequestTelemetryButton

var _latest_virtual_timestamp := -1.0
var _interpretation: VBoxContainer
var _interpretation_feedback: Label
var _history_scroll: ScrollContainer
var _history_measurements: VBoxContainer
var _history_toggle: Button
var _spacecraft: SpacecraftVisualization
var _identity: Label
var _receipt: Label
var _guidance: Label
const DASHBOARD_TITLE := "TLM-01 · Telemetry"


func _ready() -> void:
	$Panel/Margin/Column/Title.text = tr("UI_TELEMETRY")
	_warning.text = tr("UI_TELEMETRY_WARNING")
	_status.text = tr("UI_TELEMETRY_EMPTY")
	$Panel/Margin/Column/Title.text = "TLM-01 · Telemetry"
	_request_button.text = tr("UI_TELEMETRY_REQUEST")
	_request_button.pressed.connect(func() -> void: telemetry_request_requested.emit())
	$Panel/Margin/Column/CloseButton.text = tr("UI_CLOSE")
	$Panel/Margin/Column/CloseButton.pressed.connect(func() -> void: close_requested.emit())
	var column := $Panel/Margin/Column
	column.add_theme_constant_override("separation", 4)
	_guidance = $Panel/Margin/Column/Title as Label
	_guidance.text = DASHBOARD_TITLE
	_guidance.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_guidance.add_theme_font_size_override("font_size", 18)
	_guidance.add_theme_color_override("font_color", Color("d3eaf1"))
	_identity = Label.new()
	_identity.name = "SpacecraftIdentity"
	_identity.text = "Fictional training probe · awaiting packet"
	_identity.add_theme_color_override("font_color", Color("e2e8f0"))
	column.add_child(_identity)
	column.move_child(_identity, _request_button.get_index())
	_spacecraft = preload("res://scripts/spacecraft_visualization.gd").new()
	_spacecraft.name = "TelemetrySpacecraftVisualization"
	_spacecraft.custom_minimum_size.y = 96.0
	column.add_child(_spacecraft)
	column.move_child(_spacecraft, _request_button.get_index())
	_receipt = Label.new()
	_receipt.name = "TelemetryReceipt"
	_receipt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_receipt.add_theme_font_size_override("font_size", 12)
	_receipt.add_theme_color_override("font_color", Color("94a3b8"))
	column.add_child(_receipt)
	column.move_child(_receipt, _request_button.get_index())
	var filter := LineEdit.new()
	filter.name = "MeasurementFilter"
	filter.placeholder_text = "Filter history by measurement, source or provenance"
	filter.text_changed.connect(_filter_measurements)
	column.add_child(filter)
	column.move_child(filter, _measurements.get_parent().get_index())
	_history_toggle = Button.new()
	_history_toggle.name = "TelemetryHistoryToggle"
	_history_toggle.text = "Show packet history  +"
	_history_toggle.custom_minimum_size.y = 34.0
	_history_toggle.visible = false
	_history_toggle.pressed.connect(_toggle_history)
	column.add_child(_history_toggle)
	column.move_child(_history_toggle, _measurements.get_parent().get_index() + 1)
	_history_scroll = ScrollContainer.new()
	_history_scroll.name = "TelemetryHistoryScroll"
	_history_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_history_scroll.custom_minimum_size.y = 120.0
	_history_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_history_scroll.visible = false
	_history_measurements = VBoxContainer.new()
	_history_measurements.name = "TelemetryHistoryMeasurements"
	_history_measurements.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_measurements.add_theme_constant_override("separation", 8)
	_history_scroll.add_child(_history_measurements)
	column.add_child(_history_scroll)
	column.move_child(_history_scroll, _history_toggle.get_index() + 1)
	_interpretation = VBoxContainer.new()
	column.add_child(_interpretation)
	column.move_child(_interpretation, column.get_child_count() - 2)
	_interpretation_feedback = Label.new()
	_interpretation_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_interpretation.add_child(_interpretation_feedback)
	var answers := HBoxContainer.new()
	_interpretation.add_child(answers)
	for value in ["nominal", "degraded", "safe_mode", "failed"]:
		var answer := Button.new()
		answer.name = "TelemetryStatus_%s" % value
		answer.text = value
		answer.pressed.connect(func() -> void: interpretation_selected.emit(value))
		answers.add_child(answer)
	show_interpretation(false)


func show_interpretation(enabled: bool) -> void:
	if enabled:
		set_interpretation_feedback("What operational status is reported by the delivered packet?")
	_interpretation.visible = enabled


func set_interpretation_feedback(message: String) -> void:
	_interpretation_feedback.text = message


func set_guidance(message: String) -> void:
	if is_instance_valid(_guidance):
		var clean_text := message.strip_edges()
		_guidance.text = "%s  ·  %s" % [DASHBOARD_TITLE, clean_text] if not clean_text.is_empty() else DASHBOARD_TITLE
		_guidance.tooltip_text = clean_text


func _filter_measurements(query: String) -> void:
	var term := query.strip_edges().to_lower()
	for container in [_measurements, _history_measurements]:
		for card: Control in container.get_children():
			card.visible = term.is_empty() or str(card.get_meta("search_text", "")).contains(term)


func set_status(status: String) -> void:
	var key := "UI_TELEMETRY_EMPTY"
	var status_color := Color("94b3c4")
	match status:
		"waiting":
			key = "UI_TELEMETRY_WAITING"
			status_color = Color("eac16c")
		"lost":
			key = "UI_TELEMETRY_LOST"
			status_color = Color("c65d68")
		"stale":
			key = "UI_TELEMETRY_STALE"
			status_color = Color("eac16c")
		"invalid":
			key = "UI_TELEMETRY_INVALID"
			status_color = Color("c65d68")
		"available":
			key = "UI_TELEMETRY_RECEIVED"
			status_color = Color("a1e870")
	_status.text = tr(key)
	_status.add_theme_color_override("font_color", status_color)


func set_request_enabled(enabled: bool, unavailable_reason := "") -> void:
	_request_button.disabled = not enabled
	_request_button.tooltip_text = "" if enabled else unavailable_reason


func set_simulation_time(current_time_s: float) -> void:
	if _latest_virtual_timestamp >= 0.0 and current_time_s - _latest_virtual_timestamp > 5.0:
		set_status("stale")


func update_telemetry(payload: Dictionary, state: Dictionary = {}) -> bool:
	_clear_measurements(_measurements)
	_clear_measurements(_history_measurements)
	if not payload.has("packets") or not payload["packets"] is Array:
		set_status("invalid")
		return false
	var packets: Array = payload["packets"]
	if packets.is_empty():
		_latest_virtual_timestamp = -1.0
		_identity.text = "Fictional training probe · no packet received"
		_receipt.text = "Reception time unavailable. No simulated response has arrived."
		_spacecraft.update_from_state(state, state.get("link", {}))
		_history_toggle.hide()
		_history_scroll.hide()
		set_status("empty")
		return true
	var valid_measurements := 0
	_latest_virtual_timestamp = -1.0
	var newest_first := packets.duplicate()
	newest_first.reverse()
	var latest_packet: Dictionary = newest_first[0] if newest_first[0] is Dictionary else {}
	if latest_packet.is_empty():
		set_status("invalid")
		return false
	if not latest_packet.get("measurements", []) is Array:
		set_status("invalid")
		return false
	_identity.text = "Fictional training probe · %s" % str(latest_packet.get("source", "unknown source"))
	_spacecraft.update_from_state(state, state.get("link", {}))
	var generated_time := float(latest_packet.get("generated_time_s", 0.0))
	var received_time := _response_time_for_packet(state, str(latest_packet.get("packet_id", "")))
	_receipt.text = "Generated at virtual t=%.3f s · %s" % [
		generated_time,
		"received at virtual t=%.3f s" % received_time if received_time >= 0.0 else "reception time unavailable in current session state",
	]
	for packet_index in range(newest_first.size()):
		var packet_value = newest_first[packet_index]
		if not packet_value is Dictionary:
			set_status("invalid")
			return false
		var packet: Dictionary = packet_value
		var source := str(packet.get("source", "unknown source"))
		var model_version := str(packet.get("model_version", "unknown model"))
		var measurements: Variant = packet.get("measurements", [])
		if not measurements is Array:
			set_status("invalid")
			return false
		for measurement_value in measurements:
			if not measurement_value is Dictionary:
				set_status("invalid")
				return false
			var measurement: Dictionary = measurement_value
			if not measurement.has("name") or not measurement.has("value") or not measurement.has("unit"):
				set_status("invalid")
				return false
			var timestamp := float(measurement.get("generated_time_s", 0.0))
			_latest_virtual_timestamp = maxf(_latest_virtual_timestamp, timestamp)
			var destination := _measurements if packet_index == 0 else _history_measurements
			if packet_index == 0:
				_add_measurement_card(
					destination,
					str(measurement.get("name", "unknown")),
					str(measurement.get("value", "unknown")),
					str(measurement.get("unit", "")),
					timestamp,
					source,
					str(measurement.get("provenance", "unknown")),
					str(measurement.get("model_version", model_version)),
				)
			_add_measurement_card(
				_history_measurements,
				str(measurement.get("name", "unknown")),
				str(measurement.get("value", "unknown")),
				str(measurement.get("unit", "")),
				timestamp,
				source,
				str(measurement.get("provenance", "unknown")),
				str(measurement.get("model_version", model_version)),
			)
			if packet_index == 0:
				valid_measurements += 1
	if valid_measurements == 0:
		set_status("invalid")
		return false
	set_status("available")
	_history_toggle.visible = packets.size() > 1
	_history_toggle.text = "Show packet history (%d)  +" % packets.size()
	_history_scroll.visible = false
	var filter := find_child("MeasurementFilter", true, false) as LineEdit
	_filter_measurements(filter.text)
	return true


func clear_telemetry() -> void:
	_clear_measurements(_measurements)
	_clear_measurements(_history_measurements)
	_latest_virtual_timestamp = -1.0
	_identity.text = "Fictional training probe · awaiting packet"
	_receipt.text = ""
	_history_toggle.hide()
	_history_scroll.hide()
	set_status("empty")


func _clear_measurements(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _toggle_history() -> void:
	_history_scroll.visible = not _history_scroll.visible
	_history_toggle.text = "Hide packet history  −" if _history_scroll.visible else "Show packet history  +"


func _response_time_for_packet(state: Dictionary, packet_id: String) -> float:
	for command_value in state.get("commands", []):
		if not command_value is Dictionary:
			continue
		var command: Dictionary = command_value
		var result: Dictionary = command.get("result", {})
		var data: Dictionary = result.get("data", {})
		var packet: Dictionary = data.get("telemetry", {})
		if str(packet.get("packet_id", "")) == packet_id:
			var response_time: Variant = command.get("response_time_s")
			if response_time is float or response_time is int:
				return float(response_time)
	return -1.0


func _add_measurement_card(
	container: Control,
	name: String,
	value: String,
	unit: String,
	timestamp: float,
	source: String,
	provenance: String,
	model_version: String,
) -> void:
	var card := PanelContainer.new()
	card.set_meta("search_text", ("%s %s %s" % [name, source, provenance]).to_lower())
	card.name = "MeasurementCard_%d" % (container.get_child_count() + 1)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.add_child(card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 9)
	margin.add_theme_constant_override("margin_bottom", 9)
	card.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	margin.add_child(column)
	var heading := Label.new()
	heading.name = "MeasurementName"
	heading.text = name
	heading.add_theme_font_size_override("font_size", 16)
	heading.add_theme_color_override("font_color", Color("62dceb"))
	column.add_child(heading)
	var result := Label.new()
	result.name = "MeasurementValue"
	result.text = value if unit == "1" else "%s %s" % [value, unit]
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.add_theme_font_size_override("font_size", 21)
	column.add_child(result)
	var metadata := Label.new()
	metadata.name = "MeasurementProvenance"
	metadata.text = "%s: %.3f s   |   %s: %s\n%s: %s   |   %s: %s" % [
		tr("UI_TELEMETRY_TIMESTAMP"),
		timestamp,
		tr("UI_TELEMETRY_SOURCE"),
		source,
		tr("UI_TELEMETRY_PROVENANCE"),
		provenance,
		tr("UI_TELEMETRY_MODEL"),
		model_version,
	]
	if unit == "1":
		metadata.text += "\nUnit: 1 (dimensionless)"
	metadata.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	metadata.add_theme_font_size_override("font_size", 13)
	metadata.add_theme_color_override("font_color", Color("b7c6cf"))
	column.add_child(metadata)
