extends Node
class_name PatchBeyondInputManager

signal binding_capture_changed(action: String, active: bool, message: String)
signal bindings_changed
signal control_hints_changed(enabled: bool)
signal reduced_motion_changed(enabled: bool)

const DEFAULT_BINDINGS := {
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"sprint": [KEY_SHIFT],
	"crouch": [KEY_CTRL],
	"jump": [KEY_SPACE],
	"interact": [KEY_E],
	"open_menu": [KEY_ESCAPE],
	"open_help": [KEY_F1],
	"open_mission": [KEY_F2],
	"open_telemetry": [KEY_F3],
	"open_terminal": [KEY_F4],
	"open_notebook": [KEY_F5],
	"toggle_simulation_pause": [KEY_P],
}

const GAMEPLAY_ACTIONS := [
	"move_up", "move_down", "move_left", "move_right", "sprint", "crouch", "jump", "interact"
]

const CONFIG_PATH := "user://settings.cfg"
const RESOLUTIONS := [
	Vector2i(960, 640),
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]

var _config := ConfigFile.new()
var _capture_action := ""
var _config_path := CONFIG_PATH
var _escape_capture_suppression := false


func _ready() -> void:
	var configured_path := OS.get_environment("PATCH_BEYOND_SETTINGS_PATH")
	if not configured_path.is_empty():
		_config_path = configured_path
	_ensure_input_actions()
	_load_preferences()


func action_pressed(action: String) -> bool:
	if action in GAMEPLAY_ACTIONS and is_text_entry_focused():
		return false
	return Input.is_action_pressed(action)


func action_just_pressed(action: String) -> bool:
	if action in GAMEPLAY_ACTIONS and is_text_entry_focused():
		return false
	return Input.is_action_just_pressed(action)


func event_is_action_pressed(event: InputEvent, action: String) -> bool:
	if action in GAMEPLAY_ACTIONS and is_text_entry_focused():
		return false
	return event.is_action_pressed(action)


func get_movement_vector() -> Vector2:
	if is_text_entry_focused():
		return Vector2.ZERO
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	return direction.normalized() if direction.length_squared() > 1.0 else direction


func is_text_entry_focused() -> bool:
	var focus: Node = get_viewport().gui_get_focus_owner()
	while focus != null:
		if focus is LineEdit or focus is TextEdit:
			return true
		focus = focus.get_parent()
	return false


func request_binding(action: String) -> void:
	if not DEFAULT_BINDINGS.has(action):
		return
	_capture_action = action
	binding_capture_changed.emit(action, true, tr("CONTROLS_CAPTURE_PROMPT"))


func cancel_binding_capture() -> void:
	if _capture_action.is_empty():
		return
	var action := _capture_action
	_capture_action = ""
	binding_capture_changed.emit(action, false, tr("CONTROLS_CAPTURE_CANCELLED"))


func consume_escape_capture_suppression() -> bool:
	if not _capture_action.is_empty():
		cancel_binding_capture()
		return true
	if not _escape_capture_suppression:
		return false
	_escape_capture_suppression = false
	return true


func get_binding_text(action: String) -> String:
	if not InputMap.has_action(action):
		return "—"
	var names := PackedStringArray()
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and event.physical_keycode != 0:
			names.append(OS.get_keycode_string(event.physical_keycode))
	return " / ".join(names) if not names.is_empty() else "—"


func restore_default_bindings() -> void:
	for action in DEFAULT_BINDINGS:
		_apply_keys(action, DEFAULT_BINDINGS[action])
	_save_preferences()
	bindings_changed.emit()


func set_display_resolution(index: int) -> void:
	if index < 0 or index >= RESOLUTIONS.size():
		return
	var size: Vector2i = RESOLUTIONS[index]
	DisplayServer.window_set_size(size)
	_config.set_value("display", "resolution_index", index)
	_save_preferences()


func set_display_mode(fullscreen: bool) -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)
	_config.set_value("display", "fullscreen", fullscreen)
	_save_preferences()


func set_ui_scale(scale: float) -> void:
	var bounded := clampf(scale, 0.8, 1.5)
	get_window().set("content_scale_factor", bounded)
	_config.set_value("display", "ui_scale", bounded)
	_save_preferences()


func get_resolution_index() -> int:
	return int(_config.get_value("display", "resolution_index", 1))


func is_fullscreen() -> bool:
	return bool(_config.get_value("display", "fullscreen", false))


func get_ui_scale() -> float:
	return float(_config.get_value("display", "ui_scale", 1.0))


func get_show_control_hints() -> bool:
	return bool(_config.get_value("accessibility", "show_all_control_hints", false))


func set_show_control_hints(enabled: bool) -> void:
	_config.set_value("accessibility", "show_all_control_hints", enabled)
	_save_preferences()
	control_hints_changed.emit(enabled)


func get_reduced_motion_enabled() -> bool:
	return bool(_config.get_value("accessibility", "reduced_motion", false))


func set_reduced_motion_enabled(enabled: bool) -> void:
	_config.set_value("accessibility", "reduced_motion", enabled)
	_save_preferences()
	reduced_motion_changed.emit(enabled)


func _input(event: InputEvent) -> void:
	if _capture_action.is_empty() or not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var keycode := key_event.physical_keycode
	if keycode == 0:
		keycode = key_event.keycode
	var action := _capture_action
	if keycode == KEY_ESCAPE:
		cancel_binding_capture()
		_escape_capture_suppression = true
		call_deferred("_clear_escape_capture_suppression")
		get_viewport().set_input_as_handled()
		return
	if _is_key_in_use(keycode, action):
		_capture_action = ""
		binding_capture_changed.emit(action, false, tr("CONTROLS_CAPTURE_CONFLICT"))
		get_viewport().set_input_as_handled()
		return
	_apply_keys(action, [keycode])
	_capture_action = ""
	_save_preferences()
	binding_capture_changed.emit(action, false, tr("CONTROLS_CAPTURE_SAVED"))
	bindings_changed.emit()
	get_viewport().set_input_as_handled()


func _clear_escape_capture_suppression() -> void:
	_escape_capture_suppression = false


func _ensure_input_actions() -> void:
	for action in DEFAULT_BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		if InputMap.action_get_events(action).is_empty():
			_apply_keys(action, DEFAULT_BINDINGS[action])


func _load_preferences() -> void:
	var error := _config.load(_config_path)
	if error != OK:
		_apply_display_preferences()
		return
	_migrate_resolution_preference()
	for action in DEFAULT_BINDINGS:
		var stored: Variant = _config.get_value("controls", action, null)
		if stored is Array and not stored.is_empty():
			_apply_keys(action, stored)
	_migrate_notebook_binding()
	_apply_display_preferences()


func _migrate_notebook_binding() -> void:
	# Preserve the former default shortcut for existing installations while making
	# the documented F5 shortcut available after an upgrade.
	var keys: Array[int] = []
	for event in InputMap.action_get_events("open_notebook"):
		if event is InputEventKey and event.physical_keycode != 0:
			keys.append(event.physical_keycode)
	if KEY_J in keys and KEY_F5 not in keys:
		keys.push_front(KEY_F5)
		_apply_keys("open_notebook", keys)
		_config.set_value("controls", "open_notebook", keys)
		_config.save(_config_path)


func _migrate_resolution_preference() -> void:
	var version := int(_config.get_value("display", "resolution_index_version", 1))
	if version >= 2:
		return
	var old_resolutions := [Vector2i(960, 640), Vector2i(1280, 720), Vector2i(1600, 900)]
	var old_index := int(_config.get_value("display", "resolution_index", 1))
	if old_index >= 0 and old_index < old_resolutions.size():
		var previous_size: Vector2i = old_resolutions[old_index]
		var migrated_index := RESOLUTIONS.find(previous_size)
		if migrated_index >= 0:
			_config.set_value("display", "resolution_index", migrated_index)
	_config.set_value("display", "resolution_index_version", 2)
	_config.save(_config_path)


func _apply_display_preferences() -> void:
	var resolution_index := clampi(get_resolution_index(), 0, RESOLUTIONS.size() - 1)
	DisplayServer.window_set_size(RESOLUTIONS[resolution_index])
	if is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	set_ui_scale(get_ui_scale())


func _apply_keys(action: String, keycodes: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	for key_value in keycodes:
		var keycode := int(key_value)
		if keycode == 0:
			continue
		var key_event := InputEventKey.new()
		key_event.device = InputEvent.DEVICE_ID_KEYBOARD
		key_event.physical_keycode = keycode
		key_event.keycode = keycode
		InputMap.action_add_event(action, key_event)


func _is_key_in_use(keycode: int, ignored_action: String) -> bool:
	for action in DEFAULT_BINDINGS:
		if action == ignored_action:
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and event.physical_keycode == keycode:
				return true
	return false


func _save_preferences() -> void:
	for action in DEFAULT_BINDINGS:
		var keycodes: Array[int] = []
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and event.physical_keycode != 0:
				keycodes.append(event.physical_keycode)
		_config.set_value("controls", action, keycodes)
	_config.save(_config_path)
