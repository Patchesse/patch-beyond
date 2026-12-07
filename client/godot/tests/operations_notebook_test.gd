extends SceneTree

const NOTEBOOK = preload("res://scripts/operations_notebook.gd")

var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var path := OS.get_environment("TEMP").path_join("patch-beyond-notebook-test.cfg")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	OS.set_environment("PATCH_BEYOND_NOTEBOOK_PATH", path)
	var notebook := NOTEBOOK.new() as OperationsNotebook
	root.add_child(notebook)
	await process_frame
	notebook._category_editor.select(0)
	notebook._title_editor.text = "Telemetry"
	notebook._body_editor.text = "Type request_telemetry by hand."
	var save_button := notebook.find_child("SaveNotebookButton", true, false) as Button
	_expect(save_button != null, "Notebook did not show the Save note action")
	if save_button != null:
		save_button.pressed.emit()
	_expect(notebook._entries.size() == 1 and notebook._status.text.contains("stored on this computer"), "The Save note button did not persist the entry or confirm it")
	_expect(not notebook.save_note("Commands", "Telemetry", "Type request_telemetry by hand."), "Notebook did not suppress a duplicate")
	_expect(notebook._entries.size() == 1, "Duplicate save created another entry")
	_expect(notebook.save_note("Stations", "MCC-01", "Mission briefing and mission start."), "Notebook did not save a second category")
	notebook._category_filter.select(1)
	notebook._filter.text = "telemetry"
	notebook._rebuild_list()
	_expect(notebook._entry_list.get_child_count() == 1, "Category and text filters did not narrow the notebook list")
	var saved_id := str(notebook._entries[0].get("id", ""))
	notebook._select_entry(saved_id)
	_expect(notebook._title_editor.text == "Telemetry" and notebook._body_editor.text.contains("by hand"), "Opening a saved notebook item did not restore its content")
	var reloaded := NOTEBOOK.new() as OperationsNotebook
	root.add_child(reloaded)
	await process_frame
	_expect(reloaded._entries.size() == 2, "Notebook entries did not persist to ConfigFile")
	_expect(saved_id == str(reloaded._find_entry(saved_id).get("id", "")), "The notebook entry identifier changed when the same entry was reloaded")
	_expect(reloaded._find_entry(saved_id).get("body", "") == "Type request_telemetry by hand.", "Persistent note content changed after reload")
	notebook._remove_selected()
	_expect(notebook._find_entry(saved_id).is_empty(), "Remove did not delete the selected note")
	var after_remove := NOTEBOOK.new() as OperationsNotebook
	root.add_child(after_remove)
	await process_frame
	_expect(after_remove._find_entry(saved_id).is_empty(), "Removed note reappeared after reload")
	_expect(notebook.is_inside_tree() and reloaded.is_inside_tree(), "Notebook verification unexpectedly detached a live notebook")
	if _failed:
		quit(1)
	else:
		print("PASS: notebook save-button confirmation, stable IDs, categories, search, deduplication, open, remove, and ConfigFile persistence")
		quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
