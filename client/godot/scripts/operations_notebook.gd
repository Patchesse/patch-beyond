extends Control
class_name OperationsNotebook

signal close_requested

const CATEGORIES := ["Commands", "Mission Instructions", "Tutorial", "Stations", "Scientific Concepts"]
const DEFAULT_PATH := "user://operations_notebook.cfg"

var _mission: Node
var _config := ConfigFile.new()
var _config_path := DEFAULT_PATH
var _entries: Array[Dictionary] = []
var _selected_id := ""
var _filter: LineEdit
var _category_filter: OptionButton
var _category_editor: OptionButton
var _title_editor: LineEdit
var _body_editor: TextEdit
var _entry_list: VBoxContainer
var _status: Label
var _open_button: Button
var _remove_button: Button
var _panel: PanelContainer


func _ready() -> void:
	var configured_path := OS.get_environment("PATCH_BEYOND_NOTEBOOK_PATH")
	if not configured_path.is_empty():
		_config_path = configured_path
	_build_interface()
	_load_entries()
	_rebuild_list()
	get_viewport().size_changed.connect(_sync_panel_size)
	_sync_panel_size()
	hide()


func setup(mission: Node) -> void:
	_mission = mission


func _build_interface() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.025, 0.06, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	var panel := _panel
	panel.name = "OperationsNotebookPanel"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var heading := Label.new()
	heading.text = "Operations Notebook"
	heading.add_theme_font_size_override("font_size", 22)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var close := Button.new()
	close.text = "Back to Game"
	close.custom_minimum_size = Vector2(100.0, 38.0)
	close.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close)
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 8)
	column.add_child(filters)
	_category_filter = OptionButton.new()
	_category_filter.name = "NotebookCategoryFilter"
	_category_filter.add_item("All categories")
	for category in CATEGORIES:
		_category_filter.add_item(category)
	_category_filter.item_selected.connect(func(_index: int) -> void: _rebuild_list())
	filters.add_child(_category_filter)
	_filter = LineEdit.new()
	_filter.name = "NotebookSearch"
	_filter.placeholder_text = "Search saved notes"
	_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter.text_changed.connect(func(_value: String) -> void: _rebuild_list())
	filters.add_child(_filter)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	column.add_child(split)
	var list_column := VBoxContainer.new()
	list_column.custom_minimum_size.x = 320.0
	list_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_column.size_flags_stretch_ratio = 0.85
	split.add_child(list_column)
	var list_title := Label.new()
	list_title.text = "Saved entries"
	list_title.add_theme_color_override("font_color", Color("62dceb"))
	list_column.add_child(list_title)
	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_column.add_child(list_scroll)
	_entry_list = VBoxContainer.new()
	_entry_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entry_list.add_theme_constant_override("separation", 5)
	list_scroll.add_child(_entry_list)
	var editor := VBoxContainer.new()
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	editor.size_flags_stretch_ratio = 1.15
	editor.add_theme_constant_override("separation", 7)
	split.add_child(editor)
	var category_label := Label.new()
	category_label.text = "Category"
	editor.add_child(category_label)
	_category_editor = OptionButton.new()
	_category_editor.name = "NotebookCategoryEditor"
	for category in CATEGORIES:
		_category_editor.add_item(category)
	editor.add_child(_category_editor)
	_title_editor = LineEdit.new()
	_title_editor.name = "NotebookTitle"
	_title_editor.placeholder_text = "Entry title"
	editor.add_child(_title_editor)
	_body_editor = TextEdit.new()
	_body_editor.name = "NotebookBody"
	_body_editor.placeholder_text = "Write a note, or save current mission, tutorial, or command reference."
	_body_editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_editor.custom_minimum_size.y = 230.0
	editor.add_child(_body_editor)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	editor.add_child(buttons)
	var save := Button.new()
	save.name = "SaveNotebookButton"
	save.text = "Save note"
	save.pressed.connect(_save_editor_note)
	buttons.add_child(save)
	_open_button = Button.new()
	_open_button.text = "Open selected"
	_open_button.pressed.connect(_open_selected)
	_open_button.disabled = true
	buttons.add_child(_open_button)
	_remove_button = Button.new()
	_remove_button.text = "Remove"
	_remove_button.pressed.connect(_remove_selected)
	_remove_button.disabled = true
	buttons.add_child(_remove_button)
	var quick_saves := HFlowContainer.new()
	quick_saves.add_theme_constant_override("h_separation", 6)
	quick_saves.add_theme_constant_override("v_separation", 5)
	editor.add_child(quick_saves)
	_add_quick_save(quick_saves, "Save mission guidance", _save_mission_guidance)
	_add_quick_save(quick_saves, "Save tutorial step", _save_tutorial_step)
	_add_quick_save(quick_saves, "Save command catalog", _save_command_catalog)
	_add_quick_save(quick_saves, "Save station reference", _save_station_reference)
	_add_quick_save(quick_saves, "Save science notes", _save_science_reference)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color("94a3b8"))
	editor.add_child(_status)


func _sync_panel_size() -> void:
	if not is_instance_valid(_panel):
		return
	var viewport := get_viewport_rect().size
	_panel.custom_minimum_size = Vector2(clampf(viewport.x * 0.9, 700.0, 1020.0), clampf(viewport.y * 0.86, 500.0, 740.0))


func _add_quick_save(parent: Control, caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 30.0
	button.pressed.connect(action)
	parent.add_child(button)


func _load_entries() -> void:
	_entries.clear()
	if _config.load(_config_path) != OK:
		return
	var raw: Variant = _config.get_value("notebook", "entries", [])
	if not raw is Array:
		return
	var by_title: Dictionary = {}
	for value in raw:
		if not value is Dictionary:
			continue
		var entry: Dictionary = value.duplicate(true)
		var category := str(entry.get("category", ""))
		var title := str(entry.get("title", "")).strip_edges()
		var body := str(entry.get("body", "")).strip_edges()
		if category not in CATEGORIES or title.is_empty() or body.is_empty():
			continue
		if str(entry.get("id", "")).is_empty():
			entry["id"] = _make_id(category, title)
		entry["category"] = category
		entry["title"] = title
		entry["body"] = body
		by_title[_note_key(category, title)] = entry
	for entry: Dictionary in by_title.values():
		_entries.append(entry)
	_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("title", "")).to_lower() < str(b.get("title", "")).to_lower())
	_save_entries()


func _save_entries() -> bool:
	_config.set_value("notebook", "entries", _entries.duplicate(true))
	var error := _config.save(_config_path)
	if error != OK:
		if is_instance_valid(_status):
			_status.text = "Could not save notebook changes (error %d). The previous saved state was kept." % error
		return false
	return true


func save_note(category: String, title: String, body: String) -> bool:
	var clean_title := title.strip_edges()
	var clean_body := body.strip_edges()
	if category not in CATEGORIES or clean_title.is_empty() or clean_body.is_empty():
		if is_instance_valid(_status):
			_status.text = "Choose a category and enter both a title and note text."
		return false
	var key := _note_key(category, clean_title)
	for index in range(_entries.size()):
		if _note_key(str(_entries[index].get("category", "")), str(_entries[index].get("title", ""))) != key:
			continue
		_selected_id = str(_entries[index].get("id", ""))
		if str(_entries[index].get("body", "")).strip_edges() == clean_body:
			_status.text = "Duplicate skipped; this note is already saved."
			_open_selected()
			return false
		var previous: Dictionary = _entries[index].duplicate(true)
		_entries[index]["body"] = clean_body
		_entries[index]["saved_at"] = Time.get_datetime_string_from_system()
		if not _save_entries():
			_entries[index] = previous
			return false
		_status.text = "Updated the saved note."
		_rebuild_list()
		_open_selected()
		return true
	var entry := {
		"id": _make_id(category, clean_title),
		"category": category,
		"title": clean_title,
		"body": clean_body,
		"saved_at": Time.get_datetime_string_from_system(),
	}
	_entries.append(entry)
	_selected_id = str(entry["id"])
	if not _save_entries():
		_entries.pop_back()
		_selected_id = ""
		_rebuild_list()
		return false
	_status.text = "Saved to Operations Notebook. This entry is stored on this computer."
	_rebuild_list()
	_open_selected()
	return true


func _save_editor_note() -> void:
	save_note(
		CATEGORIES[clampi(_category_editor.selected, 0, CATEGORIES.size() - 1)],
		_title_editor.text,
		_body_editor.text,
	)


func _rebuild_list() -> void:
	if not is_instance_valid(_entry_list):
		return
	for child in _entry_list.get_children():
		_entry_list.remove_child(child)
		child.queue_free()
	var query := _filter.text.strip_edges().to_lower() if is_instance_valid(_filter) else ""
	var category_index := _category_filter.selected - 1 if is_instance_valid(_category_filter) else -1
	var shown := 0
	for entry in _entries:
		if category_index >= 0 and str(entry.get("category", "")) != CATEGORIES[category_index]:
			continue
		var searchable := "%s %s %s" % [entry.get("category", ""), entry.get("title", ""), entry.get("body", "")]
		if not query.is_empty() and not searchable.to_lower().contains(query):
			continue
		var button := Button.new()
		button.text = "%s · %s" % [entry.get("category", ""), entry.get("title", "")]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 40.0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_select_entry.bind(str(entry.get("id", ""))))
		_entry_list.add_child(button)
		shown += 1
	if shown == 0:
		var empty := Label.new()
		empty.text = "No saved notes match this filter."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_entry_list.add_child(empty)
	_update_selection_buttons()


func _select_entry(id: String) -> void:
	_selected_id = id
	_update_selection_buttons()
	_open_selected()


func _open_selected() -> void:
	for entry in _entries:
		if str(entry.get("id", "")) != _selected_id:
			continue
		_category_editor.select(maxi(0, CATEGORIES.find(str(entry.get("category", "")))))
		_title_editor.text = str(entry.get("title", ""))
		_body_editor.text = str(entry.get("body", ""))
		_update_selection_buttons()
		return


func _update_selection_buttons() -> void:
	var selected := _find_entry(_selected_id)
	_open_button.disabled = selected.is_empty()
	_remove_button.disabled = selected.is_empty()


func _find_entry(id: String) -> Dictionary:
	for entry in _entries:
		if str(entry.get("id", "")) == id:
			return entry
	return {}


func _remove_selected() -> void:
	if _selected_id.is_empty():
		return
	var previous_entries: Array[Dictionary] = _entries.duplicate(true)
	var previous_id := _selected_id
	for index in range(_entries.size() - 1, -1, -1):
		if str(_entries[index].get("id", "")) == _selected_id:
			_entries.remove_at(index)
			break
	_selected_id = ""
	_title_editor.clear()
	_body_editor.clear()
	if not _save_entries():
		_entries = previous_entries
		_selected_id = previous_id
		_rebuild_list()
		_open_selected()
		return
	_status.text = "Removed the saved note from this computer."
	_rebuild_list()


func _save_mission_guidance() -> void:
	if not is_instance_valid(_mission):
		return
	var guide = _mission.training.guide
	var title := "Mission guidance · %s" % str(guide.summary().get("current_objective", "Mission overview"))
	save_note("Mission Instructions", title, "%s\n\n%s" % [_mission.training.mission_description(), guide.details()])


func _save_tutorial_step() -> void:
	if not is_instance_valid(_mission) or not _mission.training.tutorial_active:
		_status.text = "Open an interactive tutorial lesson first."
		return
	var training = _mission.training
	var lesson: Dictionary = training.TUTORIAL_LESSONS[training.tutorial_index]
	save_note("Tutorial", str(lesson.get("title", "Tutorial step")), training.tutorial_instruction())


func _save_command_catalog() -> void:
	if not is_instance_valid(_mission):
		return
	var catalog: Array = _mission.terminal._command_catalog
	if catalog.is_empty():
		_status.text = "Connect to the Python simulator to load its supported command catalog."
		return
	var lines := PackedStringArray(["Authoritative supported commands from the local Python API."])
	for item in catalog:
		var command: Dictionary = item
		lines.append("%s\n%s\nSyntax: %s" % [
			str(command.get("command_type", "")),
			str(command.get("description", "")),
			str(command.get("syntax", command.get("command_type", ""))),
		])
	save_note("Commands", "Python command catalog", "\n\n".join(lines))


func _save_station_reference() -> void:
	save_note("Stations", "Facility station directory", "MCC-01 · Mission Control — mission briefing, start, resume, and results.\nREC-01 · Reception — entry desk.\nCOM-01 · Communications — command console and modeled link.\nNAV-01 · Navigation — illustrative communications schematic.\nTLM-01 · Telemetry — Python-delivered simulated measurements.\nENG-01 · Engineering — latest modeled operational state.")


func _save_science_reference() -> void:
	save_note("Scientific Concepts", "Modeled signal timing", "The Python communications model calculates one-way light time from its configured distance and derives round-trip time from both propagation legs plus its configured processing delay. The values shown by the live workstation come from the active session. They are virtual values; the project does not model a real spacecraft trajectory or current position.")


func _note_key(category: String, title: String) -> String:
	return "%s\u001f%s" % [category.strip_edges().to_lower(), title.strip_edges().to_lower()]


func _make_id(category: String, title: String) -> String:
	var key := _note_key(category, title).replace("\u001f", "-").replace(" ", "-")
	return "%s-%08x" % [key, hash(_note_key(category, title))]
