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


func _ready() -> void:
	$Panel/Margin/Column/Title.text = tr("UI_TELEMETRY")
	_warning.text = tr("UI_TELEMETRY_WARNING")
	_status.text = tr("UI_TELEMETRY_EMPTY")
	_request_button.text = tr("UI_TELEMETRY_REQUEST")
	_request_button.pressed.connect(func() -> void: telemetry_request_requested.emit())
	$Panel/Margin/Column/CloseButton.text = tr("UI_CLOSE")
	$Panel/Margin/Column/CloseButton.pressed.connect(func() -> void: close_requested.emit())
	var column := $Panel/Margin/Column
	var filter := LineEdit.new()
	filter.name = "MeasurementFilter"
	filter.placeholder_text = "Filter history by measurement, source or provenance"
	filter.text_changed.connect(_filter_measurements)
	column.add_child(filter)
	column.move_child(filter, _measurements.get_parent().get_index())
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


func _filter_measurements(query: String) -> void:
	var term := query.strip_edges().to_lower()
	for card: Control in _measurements.get_children():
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


func set_request_enabled(enabled: bool) -> void:
	_request_button.disabled = not enabled


func set_simulation_time(current_time_s: float) -> void:
	if _latest_virtual_timestamp >= 0.0 and current_time_s - _latest_virtual_timestamp > 5.0:
		set_status("stale")


func update_telemetry(payload: Dictionary) -> bool:
	for child in _measurements.get_children():
		_measurements.remove_child(child)
		child.queue_free()
	if not payload.has("packets") or not payload["packets"] is Array:
		set_status("invalid")
		return false
	var packets: Array = payload["packets"]
	if packets.is_empty():
		_latest_virtual_timestamp = -1.0
		set_status("empty")
		return true
	var valid_measurements := 0
	_latest_virtual_timestamp = -1.0
	var newest_first := packets.duplicate()
	newest_first.reverse()
	for packet_value in newest_first:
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
			_add_measurement_card(
				str(measurement.get("name", "unknown")),
				str(measurement.get("value", "unknown")),
				str(measurement.get("unit", "")),
				timestamp,
				source,
				str(measurement.get("provenance", "unknown")),
				str(measurement.get("model_version", model_version)),
			)
			valid_measurements += 1
	if valid_measurements == 0:
		set_status("invalid")
		return false
	set_status("available")
	var filter := find_child("MeasurementFilter", true, false) as LineEdit
	_filter_measurements(filter.text)
	return true


func clear_telemetry() -> void:
	for child in _measurements.get_children():
		child.queue_free()
	_latest_virtual_timestamp = -1.0
	set_status("empty")


func _add_measurement_card(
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
	card.name = "MeasurementCard_%d" % (_measurements.get_child_count() + 1)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_measurements.add_child(card)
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
