extends SceneTree

const NOTEBOOK = preload("res://scripts/operations_notebook.gd")
const ENTRY_TITLE := "Notebook restart persistence probe"
const ENTRY_BODY := "This entry must survive a separate Godot process."

var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--write-probe" in args:
		await _write_probe()
		return
	if "--read-probe" in args:
		await _read_probe()
		return
	await _run_process_pair()


func _run_process_pair() -> void:
	var path := OS.get_environment("TEMP").path_join("patch-beyond-notebook-process-test.cfg")
	if FileAccess.file_exists(path):
		var remove_error := DirAccess.remove_absolute(path)
		_expect(remove_error == OK, "Could not clear the isolated notebook persistence probe")
	OS.set_environment("PATCH_BEYOND_NOTEBOOK_PATH", path)
	var executable := OS.get_executable_path()
	var project_path := ProjectSettings.globalize_path("res://")
	var writer_output: Array = []
	var writer_exit := OS.execute(executable, ["--headless", "--path", project_path, "--script", "res://tests/notebook_process_persistence_test.gd", "--", "--write-probe"], writer_output, true)
	_expect(writer_exit == 0, "Notebook writer process failed (%d): %s" % [writer_exit, "\n".join(writer_output)])
	var reader_output: Array = []
	var reader_exit := OS.execute(executable, ["--headless", "--path", project_path, "--script", "res://tests/notebook_process_persistence_test.gd", "--", "--read-probe"], reader_output, true)
	_expect(reader_exit == 0, "Notebook reader process failed (%d): %s" % [reader_exit, "\n".join(reader_output)])
	if _failed:
		quit(1)
	else:
		print("PASS: Operations Notebook entry survived an application-process restart")
		quit(0)


func _write_probe() -> void:
	var notebook := NOTEBOOK.new() as OperationsNotebook
	root.add_child(notebook)
	await process_frame
	_expect(notebook.save_note("Commands", ENTRY_TITLE, ENTRY_BODY), "Notebook did not save the process persistence probe")
	quit(1 if _failed else 0)


func _read_probe() -> void:
	var notebook := NOTEBOOK.new() as OperationsNotebook
	root.add_child(notebook)
	await process_frame
	var found := false
	for entry in notebook._entries:
		if str(entry.get("title", "")) == ENTRY_TITLE:
			found = str(entry.get("body", "")) == ENTRY_BODY
	_expect(found, "Notebook entry was missing or changed after a separate Godot process restart")
	quit(1 if _failed else 0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
