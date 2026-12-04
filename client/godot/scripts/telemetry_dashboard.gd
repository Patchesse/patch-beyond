extends Control
class_name SimulatedTelemetryDashboard

signal close_requested
signal telemetry_request_requested

@onready var _warning: Label = $Panel/Margin/Column/Warning
@onready var _status: Label = $Panel/Margin/Column/Status
@onready var _measurements: VBoxContainer = $Panel/Margin/Column/Scroll/Measurements
@onready var _request_button: Button = $Panel/Margin/Column/RequestTelemetryButton

var _latest_virtual_timestamp := -1.0


func _ready() -> void:
	$Panel/Margin/Column/Title.text = tr("UI_TELEMETRY")
	_warning.text = tr("UI_TELEMETRY_WARNING")
	_status.text = tr("UI_TELEMETRY_EMPTY")
	_request_button.text = tr("UI_TELEMETRY_REQUEST")
	_request_button.pressed.connect(func() -> void: telemetry_request_requested.emit())
	$Panel/Margin/Column/CloseButton.text = tr("UI_CLOSE")
	$Panel/Margin/Column/CloseButton.pressed.connect(func() -> void: close_requested.emit())


func set_status(status: String) -> void:
	var key := "UI_TELEMETRY_EMPTY"
	match status:
		"waiting":
			key = "UI_TELEMETRY_WAITING"
		"lost":
			key = "UI_TELEMETRY_LOST"
		"stale":
			key = "UI_TELEMETRY_STALE"
		"invalid":
			key = "UI_TELEMETRY_INVALID"
		"available":
			key = "UI_TELEMETRY_RECEIVED"
	_status.text = tr(key)


func set_request_enabled(enabled: bool) -> void:
	_request_button.disabled = not enabled


func set_simulation_time(current_time_s: float) -> void:
	if _latest_virtual_timestamp >= 0.0 and current_time_s - _latest_virtual_timestamp > 5.0:
		set_status("stale")


func update_telemetry(payload: Dictionary) -> bool:
	for child in _measurements.get_children():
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
	for packet_value in packets:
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
			_add_line("%s: %s = %s %s" % [
				tr("UI_TELEMETRY_MEASUREMENT"),
				str(measurement.get("name", "unknown")),
				str(measurement.get("value", "unknown")),
				str(measurement.get("unit", "")),
			])
			_add_line("%s: %.3f s | %s: %s | %s: %s | %s: %s" % [
				tr("UI_TELEMETRY_TIMESTAMP"),
				timestamp,
				tr("UI_TELEMETRY_SOURCE"),
				source,
				tr("UI_TELEMETRY_PROVENANCE"),
				str(measurement.get("provenance", "unknown")),
				tr("UI_TELEMETRY_MODEL"),
				str(measurement.get("model_version", model_version)),
			])
			valid_measurements += 1
	if valid_measurements == 0:
		set_status("invalid")
		return false
	set_status("available")
	return true


func clear_telemetry() -> void:
	for child in _measurements.get_children():
		child.queue_free()
	_latest_virtual_timestamp = -1.0
	set_status("empty")


func _add_line(text_value: String) -> void:
	var label := Label.new()
	label.text = text_value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_measurements.add_child(label)
