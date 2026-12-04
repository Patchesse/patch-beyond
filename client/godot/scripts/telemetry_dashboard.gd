extends Control
class_name SimulatedTelemetryDashboard

signal close_requested

@onready var _warning: Label = $Panel/Margin/Column/Warning
@onready var _measurements: VBoxContainer = $Panel/Margin/Column/Scroll/Measurements

func _ready() -> void:
	$Panel/Margin/Column/Title.text = tr("UI_TELEMETRY")
	_warning.text = tr("UI_TELEMETRY_WARNING")
	$Panel/Margin/Column/CloseButton.text = tr("UI_CLOSE")
	$Panel/Margin/Column/CloseButton.pressed.connect(func() -> void: close_requested.emit())

func update_telemetry(payload: Dictionary) -> void:
	for child in _measurements.get_children():
		child.queue_free()
	var packets: Array = payload.get("packets", [])
	if packets.is_empty():
		_add_line(tr("UI_TELEMETRY_EMPTY"))
		return
	for packet_value in packets:
		if not packet_value is Dictionary:
			continue
		var packet: Dictionary = packet_value
		var source := str(packet.get("source", "unknown source"))
		var measurements: Array = packet.get("measurements", [])
		for measurement_value in measurements:
			if not measurement_value is Dictionary:
				continue
			var measurement: Dictionary = measurement_value
			var line := "%s = %s %s | t=%.3f s | source: %s | %s | %s" % [
				str(measurement.get("name", "unknown")),
				str(measurement.get("value", "Unknown")),
				str(measurement.get("unit", "")),
				float(measurement.get("generated_time_s", 0.0)),
				source,
				str(measurement.get("provenance", "Unknown")),
				str(measurement.get("origin", "unknown origin")),
			]
			_add_line(line)

func clear_telemetry() -> void:
	for child in _measurements.get_children():
		child.queue_free()

func _add_line(text_value: String) -> void:
	var label := Label.new()
	label.text = text_value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_measurements.add_child(label)
